class_name IslandGenerator
extends RefCounted
## Two islands in an endless sea, worked out column by column from a seed.
## Nothing changes after it is made, so any thread may ask it anything at any time.
## Column (x, z) covers x to x + 1 and z to z + 1, and its height is where its top is.

enum Surface {SAND, GRASS, ROCK}

## Meters down per meter out from the beach.
const SEABED_SLOPE: float = 0.35
## How much bays and headlands move the coast: broad ones as a share of the radius, small ones in meters.
const LOBES: float = 0.3
const NOTCHES: float = 7.0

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


class Island:
	var center: Vector2
	var radius: float
	var peak: float
	## The hill is off to one side, so the island has a gentle and a steep coast.
	var hilltop: Vector2
	## No column further than this from the center is anything but flat seabed.
	var reach: float


var _seed: int
var _islands: Array[Island] = []
var _coast: FastNoiseLite
var _ground: FastNoiseLite
var _sea_depth: float = Tuning.number("world.sea_depth")
var _palm_share: float = Tuning.number("world.palm_share")
var _rock_share: float = Tuning.number("world.rock_share")
## Where the dock meets the shore, and which way it points out to sea.
var _shore: Vector2
var _seaward: Vector2
var _dock_height: float = Tuning.number("world.dock_height")


func _init(world_seed: int) -> void:
	_seed = world_seed
	_coast = _noise(1, 1.0, 2)
	_ground = _noise(2, 0.035, 3)
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = hash([world_seed, "islands"])
	var spread: float = Tuning.number("world.island_distance_spread")
	var apart: float = Tuning.number("world.island_distance") + chance.randf_range(-spread, spread)
	_seaward = Vector2.from_angle(chance.randf() * TAU)
	for center: Vector2 in [Vector2.ZERO, _seaward * apart]:
		var island: Island = Island.new()
		island.center = center
		island.radius = chance.randf_range(
				Tuning.number("world.island_radius_min"), Tuning.number("world.island_radius_max"))
		island.peak = chance.randf_range(
				Tuning.number("world.island_peak_min"), Tuning.number("world.island_peak_max"))
		island.hilltop = center + Vector2.from_angle(chance.randf() * TAU) * island.radius * chance.randf_range(0.05, 0.3)
		island.reach = (island.radius * (1.0 + LOBES) + NOTCHES
				+ maxf(_sea_depth / SEABED_SLOPE, HARBOR_OUT + HARBOR_FADE + HARBOR_SIDE))
		_islands.append(island)
	_shore = _find_shore()


## Whole blocks above the sea; negative is under water.
func height(x: int, z: int) -> int:
	return roundi(_elevation(Vector2(x + 0.5, z + 0.5)))


## One of Surface.
func surface(x: int, z: int) -> int:
	var spot: Vector2 = Vector2(x + 0.5, z + 0.5)
	var here: float = _elevation(spot)
	if here < 1.5:
		return Surface.SAND
	var patches: float = _ground.get_noise_2d(spot.y * 2.0, spot.x * 2.0)
	if here < 2.4 + patches * 2.0:
		return Surface.SAND
	if here > _island_near(spot).peak * 0.66 + patches * 5.0:
		return Surface.ROCK
	var block: int = roundi(here)
	for side: Vector2i in TerrainData.SIDES:
		if block - height(x + side.x, z + side.y) >= 2:
			return Surface.ROCK
	return Surface.GRASS


## In world x and z. The first island, with the dock, comes first.
func island_centers() -> Array[Vector2]:
	return [_islands[0].center, _islands[1].center]


## Where to put the dock model, unchanged. The origin is in the middle of the shore end, on top of the
## planks. From there the dock runs world.dock_length out to sea along its own -Z, straight toward
## island two, and is world.dock_width wide. A sloop fits along either side, from 3 m out.
func dock_transform() -> Transform3D:
	var turn: float = atan2(-_seaward.x, -_seaward.y)
	return Transform3D(Basis(Vector3.UP, turn), Vector3(_shore.x, _dock_height, _shore.y))


## Everything standing in one chunk.
func props(chunk: Vector2i) -> Array[PropSpot]:
	var spots: Array[PropSpot] = []
	var corner: Vector2i = chunk * TerrainData.CHUNK
	var middle: Vector2 = Vector2(corner) + Vector2.ONE * TerrainData.CHUNK / 2.0
	var island: Island = _island_near(middle)
	if middle.distance_to(island.center) > island.reach + TerrainData.CHUNK:
		return spots
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = hash([_seed, "props", chunk.x, chunk.y])
	for x: int in range(corner.x, corner.x + TerrainData.CHUNK, PROP_CELL):
		for z: int in range(corner.y, corner.y + TerrainData.CHUNK, PROP_CELL):
			# Leaving the last column and a half free keeps neighbors apart.
			var column: Vector2i = Vector2i(x + chance.randi_range(0, 1), z + chance.randi_range(0, 1))
			var roll: float = chance.randf()
			var variant: int = chance.randi_range(1, 3)
			var turn: float = chance.randf() * TAU
			var kind: StringName = _prop_kind(column, roll, variant)
			if kind != &"":
				spots.append(_stand(kind, Vector2(column) + Vector2(0.5, 0.5), turn))
	var dock: Transform3D = dock_transform()
	for place: Vector2 in CARGO:
		var spot: Vector3 = dock * Vector3(place.x, 0.0, place.y)
		if TerrainData.chunk_at(floori(spot.x), floori(spot.z)) == chunk:
			spots.append(_stand(CARGO[place], Vector2(spot.x, spot.z), _seaward.angle() + place.y))
	return spots


## What stands on a column, or "" for nothing. The roll, from 0 to 1, decides.
func _prop_kind(column: Vector2i, roll: float, variant: int) -> StringName:
	if roll > _palm_share + _rock_share:
		return &""
	var ground: int = height(column.x, column.y)
	if ground < 1 or _is_by_dock(Vector2(column)):
		return &""
	var material: int = surface(column.x, column.y)
	if roll < _palm_share:
		# Beaches get fewer palms than the grass behind them.
		if material == Surface.GRASS or (material == Surface.SAND and ground >= 2 and roll < _palm_share * 0.5):
			return StringName("palm_%d" % variant)
		return &""
	if material == Surface.SAND and roll < _palm_share + _rock_share * 0.15:
		return &"barrel" if variant == 1 else &"crate"
	# A boulder is wider than its column, so it needs level or rising ground on every side.
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			if height(column.x + x, column.y + z) < ground:
				return &""
	return StringName("rock_%d" % variant)


func _is_by_dock(spot: Vector2) -> bool:
	var out: float = (spot - _shore).dot(_seaward)
	return absf((spot - _shore).cross(_seaward)) < 6.0 and out > -9.0 and out < HARBOR_OUT


## The models are made to stand with their origin on the ground.
func _stand(kind: StringName, spot: Vector2, turn: float) -> PropSpot:
	var ground: int = height(floori(spot.x), floori(spot.y))
	return PropSpot.new(kind, Transform3D(Basis(Vector3.UP, turn), Vector3(spot.x, ground, spot.y)))


func _island_near(spot: Vector2) -> Island:
	var first: bool = (spot.distance_squared_to(_islands[0].center)
			<= spot.distance_squared_to(_islands[1].center))
	return _islands[0] if first else _islands[1]


## Height before rounding to blocks, with the harbor.
func _elevation(spot: Vector2) -> float:
	var island: Island = _island_near(spot)
	var natural: float = _natural(spot, island)
	if island != _islands[0]:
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


## Height before rounding, as if there were no dock.
func _natural(spot: Vector2, island: Island) -> float:
	var offset: Vector2 = spot - island.center
	var away: float = offset.length()
	if away >= island.reach:
		return -_sea_depth
	# Sampling around a small circle makes a wavy coastline that meets itself again.
	var toward: Vector2 = offset / maxf(away, 0.001) * 0.8 + island.center
	var coast: float = (island.radius * (1.0 + LOBES * _coast.get_noise_2dv(toward))
			+ NOTCHES * _ground.get_noise_2dv(spot))
	var inland: float = coast - away
	if inland <= 0.0:
		return maxf(inland * SEABED_SLOPE, -_sea_depth)
	var hill: float = smoothstep(1.0, 0.0, spot.distance_to(island.hilltop) / (island.radius * 0.95))
	var bumps: float = _ground.get_noise_2d(spot.x + 1000.0, spot.y)
	var rise: float = smoothstep(4.0, 22.0, inland)
	return minf(inland * 0.25, 1.8) + rise * ((island.peak - 2.0) * hill * (1.0 + 0.25 * bumps) + 2.0 * bumps)


## Walks in from the sea, on the straight line from island two, to the first dry column.
func _find_shore() -> Vector2:
	var island: Island = _islands[0]
	var away: float = island.reach
	while away > 0.0 and _natural(island.center + _seaward * away, island) < BEACH_HEIGHT * 0.5:
		away -= 0.5
	return island.center + _seaward * away


func _noise(offset: int, frequency: float, octaves: int) -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = hash([_seed, offset])
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	return noise
