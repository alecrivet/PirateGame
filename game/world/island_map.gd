class_name IslandMap
extends RefCounted
## Every island in a world, worked out from the seed: the one list for maps, villages, saves and anything else.
## Nothing changes after it is made, so any thread may ask it anything at any time.

## Islands are looked up by squares of this many meters, as a power of two.
const TILE_BITS: int = 6
const TILE: float = 1 << TILE_BITS
## Meters down per meter out from the beach.
const SEABED_SLOPE: float = 0.35
const SMALLEST: float = 20.0

## Home comes first, then row by row.
var islands: Array[Island] = []
## Where everyone starts, in the middle of the world.
var home: Island

var _seed: int
var _catalog: IslandCatalog
var _by_id: Dictionary[Vector2i, Island] = {}
var _tiles: Dictionary[Vector2i, Array] = {}
## Bends the borders between the seas.
var _border: FastNoiseLite = FastNoiseLite.new()
var _bend: float = Tuning.number("world.border_bend")
var _square: float = Tuning.number("world.square")
var _radius: float = Tuning.number("world.radius")


func _init(world_seed: int, catalog: IslandCatalog = IslandCatalog.main()) -> void:
	_seed = world_seed
	_catalog = catalog
	_border.seed = hash([world_seed, "border"])
	_border.frequency = 1.0 / 1300.0
	_border.fractal_octaves = 2
	_place()
	_choose_kinds()
	_keep_promises()
	var names: Dictionary[String, bool] = {}
	for island: Island in islands:
		_finish(island, names)


## Null if there is no such island.
func island(id: Vector2i) -> Island:
	return _by_id.get(id)


## Every island with a shore within this distance of a point, nearest first.
func near(point: Vector2, distance: float) -> Array[Island]:
	var found: Array[Island] = islands.filter(func(each: Island) -> bool: return each.away(point) <= distance)
	found.sort_custom(func(a: Island, b: Island) -> bool: return a.away(point) < b.away(point))
	return found


## The island that shapes the ground here, or null for open sea. Quick enough to ask for every column.
func at(point: Vector2) -> Island:
	var tile: Variant = _tiles.get(Vector2i(floori(point.x) >> TILE_BITS, floori(point.y) >> TILE_BITS))
	if tile == null:
		return null
	var best: Island = null
	var closest: float = INF
	for each: Island in tile:
		var away: float = each.away(point)
		if away < closest:
			closest = away
			best = each
	return best if best.center.distance_to(point) < best.reach else null


## The kinds that can grow at a place, before the border is bent.
static func kinds_at(place: Vector2, catalog: IslandCatalog) -> Array[IslandKind]:
	return catalog.kinds.values().filter(func(kind: IslandKind) -> bool: return kind.grows_at(place))


## At most one island to a square, moved around inside it. Then each shrinks until there is a channel between
## it and its neighbors. Neighbors share the room equally, except that home always gets all it wants.
func _place() -> void:
	home = Island.new()
	home.radius = Tuning.number("world.home_radius")
	_by_id[Vector2i.ZERO] = home
	islands.append(home)
	var most: int = ceili(_radius / _square)
	for z: int in range(-most, most + 1):
		for x: int in range(-most, most + 1):
			var id: Vector2i = Vector2i(x, z)
			var chance: RandomNumberGenerator = _chance("island", id)
			var stray: Vector2 = Vector2(chance.randf_range(-1, 1), chance.randf_range(-1, 1)) * Tuning.number("world.stray")
			# Whole meters, so tiny differences between PCs can't grow.
			var center: Vector2 = ((Vector2(id) + stray) * _square).round()
			if (id == Vector2i.ZERO or chance.randf() > Tuning.number("world.island_share")
					or center.length() > _radius - _square / 2.0):
				continue
			var island: Island = Island.new()
			island.id = id
			island.center = center
			island.radius = _wanted_radius(chance)
			_by_id[id] = island
			islands.append(island)
	for island: Island in islands:
		if island != home:
			island.radius = floorf(clampf(island.radius, SMALLEST, maxf(_room(island), SMALLEST)))


func _wanted_radius(chance: RandomNumberGenerator) -> float:
	var roll: float = chance.randf()
	for size: Vector3 in _catalog.sizes:
		if roll < size.x:
			return chance.randf_range(size.y, size.z)
		roll -= size.x
	return _catalog.sizes[-1].z


## The largest radius that leaves every channel open.
func _room(island: Island) -> float:
	var room: float = INF
	var channel: float = Tuning.number("world.channel")
	# Further squares can't matter, because of how little islands stray.
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			var other: Island = _by_id.get(island.id + Vector2i(x, z))
			if other == null or other == island:
				continue
			var gap: float = island.center.distance_to(other.center) - channel
			room = minf(room, gap - home.radius if other == home else gap / 2.0)
	return room


func _choose_kinds() -> void:
	for island: Island in islands:
		var kinds: Array[IslandKind] = kinds_at(_bent(island.center), _catalog)
		var total: float = 0.0
		for kind: IslandKind in kinds:
			total += kind.share
		var roll: float = _chance("kind", island.id).randf() * total
		island.kind = _catalog.first
		if island == home:
			continue
		for kind: IslandKind in kinds:
			if roll < kind.share:
				_become(island, kind)
				break
			roll -= kind.share


## Some islands can't be missing from any world, so they take over others that have the room.
func _keep_promises() -> void:
	var kept: Dictionary[Island, bool] = {home: true}
	for kind: IslandKind in _catalog.kinds.values():
		if kind.promised == 0.0:
			continue
		var best: Island = null
		for island: Island in islands:
			if island.kind == kind and island.radius >= kind.promised:
				best = island
				break
		if best == null:
			best = _most_suited(kind, kept)
			if best == null:
				continue
			best.radius = maxf(best.radius, kind.promised)
			_become(best, kind)
		kept[best] = true


## An island in the right place with the room to be as big as promised, or null.
func _most_suited(kind: IslandKind, kept: Dictionary[Island, bool]) -> Island:
	var suited: Array[Island] = islands.filter(func(island: Island) -> bool:
		return not kept.has(island) and kind.grows_at(_bent(island.center)) and _room(island) >= kind.promised)
	if suited.is_empty():
		return null
	# Prefer one that only has to grow.
	var same: Array[Island] = suited.filter(func(island: Island) -> bool: return island.kind == kind)
	var from: Array[Island] = suited if same.is_empty() else same
	return from[_chance("promise " + kind.id, Vector2i.ZERO).randi_range(0, from.size() - 1)]


func _become(island: Island, kind: IslandKind) -> void:
	island.kind = kind
	island.radius = floorf(clampf(island.radius, minf(kind.smallest, maxf(_room(island), SMALLEST)), kind.largest))


func _finish(island: Island, names: Dictionary[String, bool]) -> void:
	var chance: RandomNumberGenerator = _chance("details", island.id)
	island.peak = island.radius * island.kind.peak * chance.randf_range(0.9, 1.15)
	island.facing = Vector2.from_angle(chance.randf() * TAU)
	for attempt: int in 20:
		island.title = "%s %s" % [_pick(island.kind.first_names, chance), _pick(island.kind.last_names, chance)]
		if not names.has(island.title):
			break
	names[island.title] = true
	island.reach = island.radius + Tuning.number("world.sea_depth") / SEABED_SLOPE
	var low: Vector2i = Vector2i(((island.center - Vector2.ONE * island.reach) / TILE).floor())
	var high: Vector2i = Vector2i(((island.center + Vector2.ONE * island.reach) / TILE).floor())
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			_tiles.get_or_add(Vector2i(x, z), []).append(island)


func _pick(words: PackedStringArray, chance: RandomNumberGenerator) -> String:
	return words[chance.randi_range(0, words.size() - 1)]


func _bent(place: Vector2) -> Vector2:
	var moved: Vector2 = place + _bend * Vector2(
			_border.get_noise_2dv(place), _border.get_noise_2d(place.x + 9000.0, place.y))
	return moved.limit_length(_radius)


func _chance(purpose: String, id: Vector2i) -> RandomNumberGenerator:
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = hash([_seed, purpose, id.x, id.y])
	return chance
