class_name IslandGenerator
extends RefCounted
## The land of a whole world, worked out column by column from a seed. IslandMap says where the islands are;
## this says what each one looks like, using only the numbers of its kind.
## Nothing changes after it is made, so any thread may ask it anything at any time.
## Column (x, z) covers x to x + 1 and z to z + 1, and its height is where its top is.

## Raise this whenever the same seed gives different land, because saves keep only what players changed.
const VERSION: int = 2

## What a column is made of. Each kind of island gives these its own colors.
## GRASS is low ground, ROCK is anything steep and TOP is high ground.
enum Surface {SAND, GRASS, ROCK, TOP}

## How high the beach reaches, in meters.
const BEACH_TOP: float = 1.5
## Hills start this many meters in from the coast, so none of them dips under water.
const INLAND: float = 14.0

## Props stand at most one to a square this wide, so they never touch. Divides a chunk evenly.
const PROP_CELL: int = 4
## Cargo waiting beside the shore end of the dock: meters to its right, and meters inland.
const CARGO: Dictionary[Vector2, StringName] = {
	Vector2(-3.4, 1.6): &"crate",
	Vector2(-3.6, 3.1): &"barrel",
	Vector2(3.5, 2.2): &"barrel",
}

## The ground is made level around the dock, in the dock's own space: meters to each side, inland, and
## out to sea. Its posts reach 6 m down, so the seabed there is not left to chance.
const HARBOR_SIDE: float = 9.0
const HARBOR_INLAND: float = 4.0
const HARBOR_OUT: float = 23.0
const HARBOR_DEPTH: float = 4.0
## Where the seabed reaches that depth, in meters from the shore. A sloop's stern lies 3 m out.
const HARBOR_DROP: float = 3.0
## Beyond the level part, it blends into the natural ground over this distance.
const HARBOR_FADE: float = 8.0
const BEACH_HEIGHT: float = 1.0
## Clear water a ship needs to each side of its way out.
const FAIRWAY: int = 24
## How far to look for islands the dock could face.
const HORIZON: float = 1500.0

## Every island there is.
var map: IslandMap
## The island straight out from the dock: a good first trip.
var first_stop: Island

var _seed: int
var _seabed: Array[Color] = []
var _coast: FastNoiseLite
var _ground: FastNoiseLite
var _sea_depth: float = Tuning.number("world.sea_depth")
var _harbor_reach: float = HARBOR_OUT + HARBOR_FADE * 2.0 + HARBOR_SIDE
## Where the dock meets the shore, and which way it points out to sea.
var _shore: Vector2
var _seaward: Vector2
var _dock_height: float = Tuning.number("world.dock_height")


func _init(world_seed: int, catalog: IslandCatalog = IslandCatalog.main()) -> void:
	_seed = world_seed
	_seabed = catalog.seabed
	_coast = _noise(1, 2)
	_ground = _noise(2, 3)
	map = IslandMap.new(world_seed, catalog)
	_build_harbor()


## Whole blocks above the sea; negative is under water.
func height(x: int, z: int) -> int:
	return roundi(_elevation(Vector2(x + 0.5, z + 0.5)))


## One of Surface.
func surface(x: int, z: int) -> int:
	var lowest: int = height(x, z)
	for side: Vector2i in TerrainData.SIDES:
		lowest = mini(lowest, height(x + side.x, z + side.y))
	return surface_from(x, z, height(x, z), lowest)


## The same, for whoever already knows the generated heights of a column and its lowest neighbor. Heights are the slow part.
func surface_from(x: int, z: int, block: int, lowest: int) -> int:
	if block <= BEACH_TOP:
		return Surface.SAND
	if block - lowest >= 2:
		return Surface.ROCK
	var spot: Vector2 = Vector2(x + 0.5, z + 0.5)
	var patches: float = _ground.get_noise_2dv(spot / 14.0)
	if block < BEACH_TOP + 0.9 + patches * 2.0:
		return Surface.SAND
	var island: Island = map.at(spot)
	return Surface.TOP if block > island.peak * (island.kind.high + patches * 0.15) else Surface.GRASS


## The colors of a surface at a column: its top block, and what's under that.
func colors(x: int, z: int, of_surface: int) -> Array[Color]:
	var island: Island = map.at(Vector2(x + 0.5, z + 0.5))
	if island == null:
		return _seabed
	return [island.kind.tops[of_surface], island.kind.below[of_surface]]


## Where to put the dock model, unchanged. The origin is in the middle of the shore end, on top of the
## planks. From there the dock runs world.dock_length out to sea along its own -Z, roughly toward
## first_stop, and is world.dock_width wide. A sloop fits along either side, from 3 m out.
func dock_transform() -> Transform3D:
	var turn: float = atan2(-_seaward.x, -_seaward.y)
	return Transform3D(Basis(Vector3.UP, turn), Vector3(_shore.x, _dock_height, _shore.y))


## Everything standing in one chunk.
func props(chunk: Vector2i) -> Array[PropSpot]:
	var spots: Array[PropSpot] = []
	var corner: Vector2i = chunk * TerrainData.CHUNK
	if map.near(Vector2(corner) + Vector2.ONE * TerrainData.CHUNK / 2.0, TerrainData.CHUNK).is_empty():
		return spots
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = hash([_seed, "props", chunk.x, chunk.y])
	for x: int in range(corner.x, corner.x + TerrainData.CHUNK, PROP_CELL):
		for z: int in range(corner.y, corner.y + TerrainData.CHUNK, PROP_CELL):
			# Leaving the last column and a half free keeps neighbors apart.
			var column: Vector2i = Vector2i(x + chance.randi_range(0, 1), z + chance.randi_range(0, 1))
			var roll: float = chance.randf()
			var turn: float = chance.randf() * TAU
			var model: StringName = _prop_at(column, roll)
			if model != &"":
				spots.append(_stand(model, Vector2(column) + Vector2(0.5, 0.5), turn))
	var dock: Transform3D = dock_transform()
	for place: Vector2 in CARGO:
		var spot: Vector3 = dock * Vector3(place.x, 0.0, place.y)
		if TerrainData.chunk_at(floori(spot.x), floori(spot.z)) == chunk:
			spots.append(_stand(CARGO[place], Vector2(spot.x, spot.z), _seaward.angle() + place.y))
	return spots


## What stands on a column, or "" for nothing. The roll, from 0 to 1, decides.
func _prop_at(column: Vector2i, roll: float) -> StringName:
	var island: Island = map.at(Vector2(column) + Vector2(0.5, 0.5))
	if island == null:
		return &""
	var ground: int = height(column.x, column.y)
	if ground < 1 or _is_by_dock(Vector2(column)):
		return &""
	var material: int = surface(column.x, column.y)
	for prop: IslandProp in island.kind.props:
		if prop.on != material:
			continue
		if roll < prop.chance:
			return prop.model if ground >= prop.above and (not prop.level or _is_level(column, ground)) else &""
		roll -= prop.chance
	return &""


## Whether no neighboring column is lower.
func _is_level(column: Vector2i, ground: int) -> bool:
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			if height(column.x + x, column.y + z) < ground:
				return false
	return true


func _is_by_dock(spot: Vector2) -> bool:
	var out: float = (spot - _shore).dot(_seaward)
	return absf((spot - _shore).cross(_seaward)) < 6.0 and out > -9.0 and out < HARBOR_OUT


## The models are made to stand with their origin on the ground.
func _stand(kind: StringName, spot: Vector2, turn: float) -> PropSpot:
	var ground: int = height(floori(spot.x), floori(spot.y))
	return PropSpot.new(kind, Transform3D(Basis(Vector3.UP, turn), Vector3(spot.x, ground, spot.y)))


## Height before rounding to blocks, with the harbor.
func _elevation(spot: Vector2) -> float:
	var island: Island = map.at(spot)
	if island == null:
		return -_sea_depth
	var natural: float = _natural(spot, island)
	if island != map.home or spot.distance_squared_to(_shore) > _harbor_reach * _harbor_reach:
		return natural
	var from_shore: Vector2 = spot - _shore
	var out: float = from_shore.dot(_seaward)
	var past: Vector2 = Vector2(
			maxf(absf(from_shore.cross(_seaward)) - HARBOR_SIDE, 0.0),
			maxf(maxf(out - HARBOR_OUT, -HARBOR_INLAND - out), 0.0))
	if past.x >= HARBOR_FADE or past.y >= HARBOR_FADE:
		return natural
	var level: float = lerpf(BEACH_HEIGHT, -HARBOR_DEPTH, clampf(out / HARBOR_DROP, 0.0, 1.0))
	return lerpf(level, natural, smoothstep(0.0, HARBOR_FADE, past.length()))


## Height before rounding, as if there were no dock. Every outline comes from the numbers of the island's kind.
func _natural(spot: Vector2, island: Island) -> float:
	var offset: Vector2 = spot - island.center
	var away: float = offset.length()
	var kind: IslandKind = island.kind
	var radius: float = island.radius
	var inland: float = _inland(spot, offset, away, island)
	if inland <= 0.0:
		return maxf(inland * IslandMap.SEABED_SLOPE, -_sea_depth)
	var climbed: float = minf(inland / (radius * kind.climb), 1.0)
	if kind.lopsided > 0.0:
		# The far side reaches the top almost at once, which makes a cliff.
		var end: float = 0.18 + 0.82 * smoothstep(-0.2, 0.5, offset.dot(island.facing) / radius)
		climbed = minf(climbed / lerpf(1.0, end, kind.lopsided), 1.0)
	var rise: float
	if kind.terraces > 0.0:
		rise = _terraced(climbed, offset, spot, kind)
	else:
		rise = smoothstep(0.0, 1.0, climbed)
	if kind.ridges > 0.0:
		var ridge: float = 1.0 - minf(absf(_coast.get_noise_2dv(spot / (radius * 0.6))) * 1.6, 1.0)
		rise *= lerpf(1.0, 0.3 + 0.7 * ridge * ridge * ridge, kind.ridges)
	var bumps: float = 0.0
	if kind.bumps > 0.0:
		bumps = kind.bumps * _ground.get_noise_2d(spot.x / 45.0 + 100.0, spot.y / 45.0) * smoothstep(0.0, INLAND, inland)
	return BEACH_TOP * minf(inland / kind.beach, 1.0) + island.peak * rise + bumps


## Meters in from the coast; below zero is out at sea. Noise only ever eats into the radius,
## so the channel between islands stays open.
func _inland(spot: Vector2, offset: Vector2, away: float, island: Island) -> float:
	var kind: IslandKind = island.kind
	var radius: float = island.radius
	var bay: float = smoothstep(-0.45, 0.45, _coast.get_noise_2dv(spot / maxf(radius * 0.8, 30.0)))
	var inland: float = radius * (1.0 - kind.bays * bay) - away
	if kind.inlets > 0.0:
		var cut: float = 1.0 - absf(_coast.get_noise_2d(spot.x / (radius * 1.1) + 50.0, spot.y / (radius * 1.1))) * 7.0
		inland -= maxf(cut, 0.0) * radius * kind.inlets * smoothstep(0.15, 0.7, away / radius)
	if kind.lagoon > 0.0:
		inland = minf(inland, away - radius * kind.lagoon)
	if kind.gate > 0.0 and offset.dot(island.facing) > 0.0:
		inland = minf(inland, absf(offset.cross(island.facing)) - kind.gate / 2.0)
	return inland


## From 0 to 1, in flat steps with cliffs between. A spiral tilts every step just enough to meet the next one
## after going around once.
func _terraced(climbed: float, offset: Vector2, spot: Vector2, kind: IslandKind) -> float:
	var steps: float = kind.terraces
	if kind.spiral > 0.0:
		var around: float = (offset.angle() + PI) / TAU
		# One ledge more than there are turns: the last is the flat top.
		var turn: float = climbed * (steps + 1.0) - around
		return clampf((floorf(turn) + smoothstep(0.75, 1.0, turn - floorf(turn)) + around) / steps, 0.0, 1.0)
	# Wavy edges, or it would look like a wedding cake.
	var level: float = clampf(climbed + 0.12 * _ground.get_noise_2dv(spot / 70.0) * minf(climbed * 5.0, 1.0), 0.0, 1.0) * steps
	return (floorf(level) + smoothstep(0.75, 1.0, level - floorf(level))) / steps


## Points the dock at the nearest island that makes a good first trip, or close to it, wherever a ship can
## lie at the dock and leave, and players can walk ashore.
func _build_harbor() -> void:
	var trips: Array[Island] = map.near(map.home.center, HORIZON).filter(func(island: Island) -> bool:
		return (island != map.home and _is_in_plain_sight(island)
				and island.away(map.home.center) - map.home.radius >= Tuning.number("world.first_trip")))
	for turn: int in range(0, 181, 5):
		for island: Island in trips.slice(0, 5):
			for side: int in ([1, -1] if turn > 0 else [1]):
				first_stop = island
				_seaward = map.home.center.direction_to(island.center).rotated(deg_to_rad(turn * side))
				_shore = _find_shore()
				if _is_good_harbor():
					return
	push_error("Seed %d has no good place for the dock" % _seed)


## Whether no other island lies on the way there from home.
func _is_in_plain_sight(island: Island) -> bool:
	for other: Island in map.near(map.home.center, HORIZON):
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(other.center, map.home.center, island.center)
		if other != map.home and other != island and other.away(nearest) < FAIRWAY:
			return false
	return true


## Walks in from the sea to the first dry column.
func _find_shore() -> Vector2:
	var away: float = map.home.radius
	while away > 0.0 and _natural(map.home.center + _seaward * away, map.home) < BEACH_HEIGHT * 0.5:
		away -= 0.5
	return map.home.center + _seaward * away


func _is_good_harbor() -> bool:
	for across: int in range(-FAIRWAY, FAIRWAY + 1, 6):
		for out: int in range(int(HARBOR_OUT), int(map.home.radius) + FAIRWAY, 6):
			if _natural(_from_shore(across, out), map.home) > -HARBOR_DEPTH:
				return false
	for across: int in range(-6, 7, 6):
		for inland: int in range(4, 40, 4):
			if _natural(_from_shore(across, -inland), map.home) < BEACH_HEIGHT * 0.5:
				return false
	# Straight up the beach, nobody should walk into a wall.
	for across: int in range(-1, 2):
		var last: int = roundi(BEACH_HEIGHT)
		for inland: int in range(1, 40):
			var next: int = roundi(_elevation(_from_shore(across, -inland)))
			if absi(next - last) > 1:
				return false
			last = next
	return true


func _from_shore(across: float, out: float) -> Vector2:
	return _shore + _seaward * out + _seaward.orthogonal() * across


## Sizes are given by dividing the place, so the noise itself has a frequency of 1.
func _noise(offset: int, octaves: int) -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = hash([_seed, offset])
	noise.frequency = 1.0
	noise.fractal_octaves = octaves
	return noise
