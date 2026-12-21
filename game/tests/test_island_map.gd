extends TestCase
## Where the islands of a world are, on many seeds.

const SEEDS: int = 60


func test_same_seed_gives_the_same_islands() -> void:
	equal(_describe(IslandMap.new(7)), _describe(IslandMap.new(7)), "seed 7")
	check(_describe(IslandMap.new(7)) != _describe(IslandMap.new(8)), "seed 8 is another world")


## The same on every kind of PC, or friends would stand on different islands.
## If you meant to change the land, raise IslandGenerator.VERSION and put the new answer here.
func test_known_answer() -> void:
	var land: IslandGenerator = IslandGenerator.new(1)
	var seen: PackedInt32Array = []
	for island: Island in land.map.islands:
		seen.append_array([island.id.x, island.id.y, int(island.center.x), int(island.center.y), int(island.radius)])
		for step: int in 40:
			var spot: Vector2 = island.center + Vector2.from_angle(step * 2.4) * island.radius * step / 40.0
			seen.append(land.height(floori(spot.x), floori(spot.y)))
			seen.append(land.surface(floori(spot.x), floori(spot.y)))
	equal([IslandGenerator.VERSION, seen.size(), hash(seen)], [2, 12155, 1976988871], "version, numbers and their hash")


func test_a_channel_stays_open_between_all_islands() -> void:
	for world_seed: int in range(1, SEEDS + 1):
		var map: IslandMap = IslandMap.new(world_seed)
		check(map.islands.size() >= 100, "seed %d has %d islands" % [world_seed, map.islands.size()])
		for i: int in map.islands.size():
			for j: int in i:
				var gap: float = map.islands[i].away(map.islands[j].center) - map.islands[j].radius
				if gap < Tuning.number("world.channel"):
					check(false, "seed %d: %s and %s are %.0f m apart" % [
							world_seed, map.islands[i].title, map.islands[j].title, gap])


func test_every_world_keeps_its_promises() -> void:
	for world_seed: int in range(1, SEEDS + 1):
		var map: IslandMap = IslandMap.new(world_seed)
		equal(map.home, map.islands[0], "home comes first")
		equal(map.home.center, Vector2.ZERO, "seed %d home" % world_seed)
		equal(map.home.kind, IslandCatalog.main().first, "seed %d home kind" % world_seed)
		for kind: IslandKind in IslandCatalog.main().kinds.values():
			check(map.islands.any(func(island: Island) -> bool: return island.kind == kind and island.radius >= kind.promised),
					"seed %d has no large enough %s" % [world_seed, kind.id])


func test_islands_fit_their_kind() -> void:
	for world_seed: int in range(1, SEEDS + 1):
		var titles: Dictionary[String, bool] = {}
		for island: Island in IslandMap.new(world_seed).islands:
			check(island.radius >= IslandMap.SMALLEST and island.radius <= island.kind.largest,
					"seed %d: %s has a radius of %.0f m" % [world_seed, island.title, island.radius])
			check(not titles.has(island.title), "seed %d has two islands called %s" % [world_seed, island.title])
			titles[island.title] = true


## Rare things stay rare.
func test_a_kind_is_as_common_as_its_share() -> void:
	var counts: Dictionary[StringName, int] = {}
	for world_seed: int in range(1, SEEDS + 1):
		for island: Island in IslandMap.new(world_seed).islands:
			counts[island.kind.id] = counts.get(island.kind.id, 0) + 1
	for kind: IslandKind in IslandCatalog.main().kinds.values():
		var each: float = counts[kind.id] / float(SEEDS)
		if kind.share < 0.1:
			check(each >= 1.0 and each <= 6.0, "%s: %.1f in each world" % [kind.id, each])
		else:
			check(each >= 10.0, "%s: %.1f in each world" % [kind.id, each])


func test_finding_islands() -> void:
	var map: IslandMap = IslandMap.new(3)
	var spot: Vector2 = Vector2(900, -1200)
	var found: Array[Island] = map.near(spot, 800.0)
	check(found.size() > 1, "some are near")
	for i: int in found.size():
		check(found[i].away(spot) <= 800.0, "%s is near enough" % found[i].title)
		check(i == 0 or found[i].away(spot) >= found[i - 1].away(spot), "nearest first")
	for island: Island in map.islands:
		equal(map.island(island.id), island, "found by its id")
		equal(map.at(island.center), island, "found by its place")
		if map.near(spot, 800.0).has(island) != (island.away(spot) <= 800.0):
			check(false, "%s is wrongly in or out" % island.title)
	equal(map.island(Vector2i(99, 99)), null, "no such island")
	equal(map.at(Vector2(9000, 9000)), null, "open sea")


func _describe(map: IslandMap) -> Array:
	return map.islands.map(func(island: Island) -> Array:
		return [island.id, island.center, island.radius, island.kind.id, island.title, island.peak, island.facing])
