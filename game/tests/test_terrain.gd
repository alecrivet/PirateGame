extends TestCase
## Measures the finished columns, block by block, the way a player or a ship would meet them.

const SHARDS := 4
const SEEDS: int = 20
const SIDES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
## A ship lying at the dock, measured in the dock's own space: it can be on either side.
const BERTH_NEAR: float = 3.0
const BERTH_FAR: float = 23.0
const BERTH_WIDE: float = 8.0


## The generated land as ships meet it.
class Land extends Ground:
	var generator: IslandGenerator

	func dock_transform() -> Transform3D:
		return generator.dock_transform()

	func is_land(point: Vector2, draft: float) -> bool:
		return generator.height(floori(point.x), floori(point.y)) > -draft


func test_same_seed_gives_the_same_land() -> void:
	var first: IslandGenerator = IslandGenerator.new(7)
	var again: IslandGenerator = IslandGenerator.new(7)
	var other: IslandGenerator = IslandGenerator.new(8)
	var different: int = 0
	for x: int in range(-100, 100):
		for z: int in range(-100, 100):
			var height: int = first.height(x, z)
			if height != again.height(x, z) or first.surface(x, z) != again.surface(x, z):
				check(false, "seed 7 differs from itself at %d, %d" % [x, z])
				return
			different += 1 if height != other.height(x, z) else 0
	check(different > 2000, "only %d columns differ between seeds 7 and 8" % different)
	equal(first.dock_transform(), again.dock_transform(), "dock")
	for chunk: Vector2i in [Vector2i(0, 0), Vector2i(-1, -1), Vector2i(0, -1)]:
		equal(_describe(first.props(chunk)), _describe(again.props(chunk)), "props in %s" % chunk)


## Chunks are built on worker threads.
func test_threads_give_the_same_land() -> void:
	var land: IslandGenerator = IslandGenerator.new(3)
	var rows: Array[PackedInt32Array] = []
	rows.resize(64)
	var build_row: Callable = func(row: int) -> void:
		var heights: PackedInt32Array = []
		for x: int in range(-64, 64):
			heights.append(land.height(x, row - 32) * 10 + land.surface(x, row - 32))
		rows[row] = heights
	var task: int = WorkerThreadPool.add_group_task(build_row, rows.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	var threaded: Array[PackedInt32Array] = rows.duplicate()
	for row: int in rows.size():
		build_row.call(row)
	check(threaded == rows, "threads and the main thread disagree")


## Chunks, ships and other islands all count on this.
func test_no_land_outside_an_islands_radius() -> void:
	for world_seed: int in range(1, SEEDS + 1):
		var land: IslandGenerator = IslandGenerator.new(world_seed)
		for island: Island in land.map.islands:
			for step: int in 24:
				var spot: Vector2 = island.center + Vector2.from_angle(TAU * step / 24.0) * (island.radius + 2.0)
				if _height_at(land, spot) > 0:
					check(false, "seed %d: %s has land at %s" % [world_seed, island.title, spot])


## Nobody should sail to an island that's under water, or a flat pancake where a mountain should be.
func test_every_island_is_worth_landing_on() -> void:
	for world_seed: int in range(1, SEEDS + 1):
		var land: IslandGenerator = IslandGenerator.new(world_seed)
		for island: Island in land.map.islands:
			var dry: int = 0
			var asked: int = 0
			var tallest: int = 0
			var step: int = maxi(int(island.radius / 14.0), 1)
			for x: int in range(-int(island.radius), int(island.radius) + 1, step):
				for z: int in range(-int(island.radius), int(island.radius) + 1, step):
					if x * x + z * z > island.radius * island.radius:
						continue
					var height: int = _height_at(land, island.center + Vector2(x, z))
					asked += 1
					dry += 1 if height > 0 else 0
					tallest = maxi(tallest, height)
			var title: String = "seed %d: %s, a %s of %.0f m, " % [world_seed, island.title, island.kind.id, island.radius]
			check(dry > asked * 0.2, title + "is %d%% land" % (100 * dry / asked))
			check(tallest >= island.peak * 0.4, title + "is %d m tall, not %.0f" % [tallest, island.peak])


## Large islands show every ground their kind has, except that not all have cliffs.
func test_large_islands_have_a_beach_and_low_ground() -> void:
	for world_seed: int in range(1, 6):
		var land: IslandGenerator = IslandGenerator.new(world_seed)
		for island: Island in land.map.islands:
			if island.radius < 100.0:
				continue
			var counts: PackedInt32Array = [0, 0, 0, 0]
			for x: int in range(-int(island.radius), int(island.radius), 5):
				for z: int in range(-int(island.radius), int(island.radius), 5):
					var column: Vector2i = Vector2i(island.center) + Vector2i(x, z)
					if land.height(column.x, column.y) > 0:
						counts[land.surface(column.x, column.y)] += 1
			for kind: IslandGenerator.Surface in [IslandGenerator.Surface.SAND, IslandGenerator.Surface.GRASS]:
				check(counts[kind] > 5, "seed %d: %s has %s" % [world_seed, island.title, counts])


func test_channels_are_deep_enough_for_any_ship() -> void:
	for world_seed: int in range(1, SEEDS + 1):
		var land: IslandGenerator = IslandGenerator.new(world_seed)
		for island: Island in land.map.islands:
			for other: Island in land.map.near(island.center, 400.0):
				if other == island:
					continue
				var way: Vector2 = island.center.direction_to(other.center)
				var gap: float = island.away(other.center) - other.radius
				var middle: Vector2 = island.center + way * (island.radius + gap / 2.0)
				for side: int in range(-20, 21, 10):
					var spot: Vector2 = middle + way.orthogonal() * side
					check(_height_at(land, spot) <= -8, "seed %d: %d m deep between %s and %s" % [
							world_seed, -_height_at(land, spot), island.title, other.title])


## A lagoon with a gate is there to sail into.
func test_a_sloop_can_sail_through_every_gate() -> void:
	var gates: int = 0
	for world_seed: int in range(1, SEEDS + 1):
		var land: IslandGenerator = IslandGenerator.new(world_seed)
		for island: Island in land.map.islands:
			if island.kind.gate == 0.0:
				continue
			gates += 1
			for along: int in range(0, int(island.radius) + 30, 3):
				for across: int in range(-6, 7, 3):
					var spot: Vector2 = island.center + island.facing * along + island.facing.orthogonal() * across
					check(_height_at(land, spot) <= -3, "seed %d: the gate of %s is blocked at %s" % [
							world_seed, island.title, spot])
	check(gates >= SEEDS, "only %d gates in %d worlds" % [gates, SEEDS])


## A spiral is a path: anyone who can jump one block gets to the top.
func test_every_spiral_can_be_climbed() -> void:
	var climbed: int = 0
	for world_seed: int in range(1, SEEDS + 1):
		var land: IslandGenerator = IslandGenerator.new(world_seed)
		for island: Island in land.map.islands:
			if island.kind.spiral == 0.0:
				continue
			climbed += 1
			var top: Vector2i = Vector2i(island.center.floor())
			for x: int in range(-4, 5):
				for z: int in range(-4, 5):
					var column: Vector2i = Vector2i(island.center.floor()) + Vector2i(x, z)
					if land.height(column.x, column.y) > land.height(top.x, top.y):
						top = column
			var lowest: int = _reachable(land, top).values().min()
			check(lowest <= 2, "seed %d: the way up %s starts at %d m of %d" % [
					world_seed, island.title, lowest, land.height(top.x, top.y)])
	check(climbed >= SEEDS, "only %d spirals in %d worlds" % [climbed, SEEDS])


func test_dock_joins_land_to_deep_water() -> void:
	for world_seed: int in range(1, SEEDS + 1):
		var land: IslandGenerator = IslandGenerator.new(world_seed)
		var dock: Transform3D = land.dock_transform()
		var title: String = "seed %d dock " % world_seed
		check(dock.basis.is_equal_approx(dock.basis.orthonormalized()) and dock.basis.y == Vector3.UP,
				title + "stands level and full size")
		var out: Vector2 = Vector2(-dock.basis.z.x, -dock.basis.z.z)
		var start: Vector2 = Vector2(dock.origin.x, dock.origin.z)
		var off: float = rad_to_deg(absf(out.angle_to(start.direction_to(land.first_stop.center))))
		check(off < 40.0, title + "points %.0f degrees away from the first stop" % off)
		var trip: float = land.first_stop.away(start)
		check(trip >= 150.0 and trip <= 900.0, title + "is %.0f m from the first stop" % trip)
		check(start.distance_to(land.map.home.center) < land.map.home.radius, title + "belongs to home")
		var top: float = dock.origin.y
		for across: float in [-1.9, 0.0, 1.9]:
			for inland: float in [0.8, 1.5, 3.0]:
				var step: float = absf(top - _height_at(land, _in_dock(dock, across, -inland)))
				check(step <= 0.25, title + "is a %.2f m step from the shore" % step)
			for along: float in range(0, 17):
				var ground: int = _height_at(land, _in_dock(dock, across, along))
				check(ground < top, title + "is buried %d m along" % along)
				check(ground >= top - 6.1, title + "posts miss the seabed %d m along" % along)
		for along: float in range(int(BERTH_NEAR), int(BERTH_FAR) + 1):
			for across: float in range(-int(BERTH_WIDE), int(BERTH_WIDE) + 1):
				var depth: int = -_height_at(land, _in_dock(dock, across, along))
				check(depth >= 3, title + "berth is %d m deep at %d, %d" % [depth, across, along])


## The numbers other tasks use for the dock must describe the real model.
func test_dock_numbers_match_the_model() -> void:
	var model: MeshInstance3D = (load("res://assets/models/dock.glb") as PackedScene).instantiate()
	var bounds: AABB = model.transform * model.get_aabb()
	near(bounds.end.z, 0.0, 0.01, "starts at the shore")
	near(-bounds.position.z, Tuning.number("world.dock_length"), 0.01, "length")
	near(bounds.size.x, Tuning.number("world.dock_width"), 0.01, "width")
	near(bounds.position.y, -6.0, 0.01, "posts")
	model.free()


## Uses the real ship and the real berth, so a change to either shows up here.
func test_sloop_floats_at_its_berth_and_can_leave() -> void:
	var layout: ShipLayout = ShipLayout.load_file("res://ships/sloop_layout.json")
	var model: SailModel = SailModel.new(layout)
	for world_seed: int in range(1, SEEDS + 1):
		var land: Land = Land.new()
		land.generator = IslandGenerator.new(world_seed)
		var heading: float = land.berth_heading()
		var out: Vector2 = Vector2(sin(heading), -cos(heading))
		for along: int in range(0, 41, 2):
			var place: Vector2 = land.berth_position(5.0) + out * along
			var touching: int = model.touching(place, heading, land.is_blocked.bind(layout.draft))
			equal(touching, 0, "seed %d: hull points aground %d m from the berth" % [world_seed, along])
		land.free()


## A 12 m wide lane, at least 3 m deep all the way, found by searching column by column.
func test_sloop_can_sail_from_the_dock_to_the_first_stop() -> void:
	for world_seed: int in range(1, SEEDS + 1):
		var land: IslandGenerator = IslandGenerator.new(world_seed)
		check(_can_sail(land), "seed %d: no way through" % world_seed)


## Steps of one block, which is all a jump can clear.
func test_player_can_walk_inland_from_the_dock() -> void:
	for world_seed: int in range(1, SEEDS + 1):
		var land: IslandGenerator = IslandGenerator.new(world_seed)
		var start: Vector2i = Vector2i(_in_dock(land.dock_transform(), 0.0, -1.5).floor())
		var seen: Dictionary[Vector2i, int] = _reachable(land, start)
		var highest: int = seen.values().max()
		check(seen.size() > 10000 and highest >= 10,
				"seed %d: only %d columns up to %d m can be reached" % [world_seed, seen.size(), highest])


func test_props_stand_on_the_ground() -> void:
	var counts: Dictionary[StringName, int] = {}
	for world_seed: int in range(1, 9):
		var land: IslandGenerator = IslandGenerator.new(world_seed)
		var dock: Transform3D = land.dock_transform()
		# Home, with the dock, and one island of each kind.
		var visited: Dictionary[StringName, Island] = {}
		for island: Island in land.map.islands:
			if island.radius < 120.0 and not visited.has(island.kind.id):
				visited[island.kind.id] = island
		for island: Island in [land.map.home] + visited.values():
			var middle: Vector2i = TerrainData.chunk_at(int(island.center.x), int(island.center.y))
			var spots: Array[PropSpot] = []
			for x: int in range(-3, 4):
				for z: int in range(-3, 4):
					var chunk: Vector2i = middle + Vector2i(x, z)
					for spot: PropSpot in land.props(chunk):
						var column: Vector2i = _column_of(spot)
						equal(TerrainData.chunk_at(column.x, column.y), chunk, "seed %d chunk" % world_seed)
						spots.append(spot)
			for spot: PropSpot in spots:
				counts[spot.kind] = counts.get(spot.kind, 0) + 1
				var title: String = "seed %d %s at %s " % [world_seed, spot.kind, spot.transform.origin]
				var column: Vector2i = _column_of(spot)
				var ground: int = land.height(column.x, column.y)
				check(ground >= 1, title + "is in the water")
				equal(spot.transform.origin.y, float(ground), title + "height")
				var local: Vector3 = dock.affine_inverse() * spot.transform.origin
				check(absf(local.x) > 2.5 or local.z > 6.0 or local.z < -24.0, title + "blocks the dock")
				for other: PropSpot in spots:
					if other != spot and other.transform.origin.distance_squared_to(spot.transform.origin) <= 1.44:
						check(false, title + "touches another")
			check(spots.size() >= 5 or island.radius < 60.0, "seed %d: %s has %d props" % [world_seed, island.title, spots.size()])
	for kind: IslandKind in IslandCatalog.main().kinds.values():
		for prop: IslandProp in kind.props:
			check(counts.has(prop.model), "%s is never used" % prop.model)


func test_column_can_change_by_eight_and_no_more() -> void:
	var land: IslandGenerator = IslandGenerator.new(1)
	for column: Vector2i in [Vector2i(0, 0), Vector2i(-20, -7), Vector2i(6000, 200)]:
		var original: int = land.height(column.x, column.y)
		var kept: int = land.surface(column.x, column.y)
		for change: int in [8, -8]:
			var data: TerrainData = TerrainData.new(land)
			check(data.set_column(column.x, column.y, original + change, IslandGenerator.Surface.ROCK),
					"%+d at %s is accepted" % [change, column])
			equal(data.height(column.x, column.y), original + change, "height")
			equal(data.surface(column.x, column.y), int(IslandGenerator.Surface.ROCK), "surface")
			# Still measured from the original, not from the last change.
			check(not data.set_column(column.x, column.y, original + change + signi(change), 0), "one more is refused")
			equal(data.height(column.x, column.y), original + change, "height after refusal")
		var fresh: TerrainData = TerrainData.new(land)
		var sent: Array[Vector2i] = _listen(fresh)
		for change: int in [9, -9, 1000]:
			check(not fresh.set_column(column.x, column.y, original + change, kept), "%+d is refused" % change)
		check(not fresh.set_column(column.x, column.y, original, 4), "an unknown surface is refused")
		check(not fresh.set_column(column.x, column.y, original, -1), "a negative surface is refused")
		equal(fresh.height(column.x, column.y), original, "height is unchanged")
		equal(fresh.surface(column.x, column.y), kept, "surface is unchanged")
		check(fresh.changes().is_empty() and sent.is_empty(), "nothing was recorded or announced")


func test_undoing_a_change_forgets_it() -> void:
	var land: IslandGenerator = IslandGenerator.new(1)
	var data: TerrainData = TerrainData.new(land)
	data.set_column(3, 4, land.height(3, 4) + 2, 0)
	var sent: Array[Vector2i] = _listen(data)
	check(data.set_column(3, 4, land.height(3, 4), land.surface(3, 4)), "accepted")
	check(data.changes().is_empty(), "nothing left to save")
	equal(sent, [Vector2i(0, 0)] as Array[Vector2i], "announced once")
	check(data.set_column(3, 4, land.height(3, 4), land.surface(3, 4)), "same again is fine")
	equal(sent.size(), 1, "but not announced")


func test_saved_changes_reload_the_same() -> void:
	var land: IslandGenerator = IslandGenerator.new(5)
	var data: TerrainData = TerrainData.new(land)
	for i: int in 200:
		var x: int = i * 7 % 90 - 45
		var z: int = i * 13 % 110 - 55
		data.set_column(x, z, land.height(x, z) + i % 17 - 8, i % 3)
	var saved: Dictionary[Vector2i, Vector2i] = data.changes()
	check(saved.size() > 150, "%d changes" % saved.size())
	var copy: TerrainData = TerrainData.new(IslandGenerator.new(5))
	copy.set_column(500, 500, copy.height(500, 500) + 1, 0)
	var sent: Array[Vector2i] = _listen(copy)
	copy.load_changes(saved)
	equal(copy.changes(), saved, "changes")
	for x: int in range(-60, 60):
		for z: int in range(-60, 60):
			if copy.height(x, z) != data.height(x, z) or copy.surface(x, z) != data.surface(x, z):
				check(false, "differs at %d, %d" % [x, z])
				return
	for chunk: Vector2i in [Vector2i(0, 0), Vector2i(-1, -1), Vector2i(15, 15)]:
		equal(sent.count(chunk), 1, "%s announced once" % chunk)
	# What was handed out is a copy, so later digging cannot leak into it.
	var before: int = saved.size()
	copy.set_column(300, 300, copy.height(300, 300) + 1, 0)
	equal(saved.size(), before, "saved changes stay as they were")


func test_loading_skips_impossible_changes() -> void:
	var land: IslandGenerator = IslandGenerator.new(5)
	var data: TerrainData = TerrainData.new(land)
	var good: Vector2i = Vector2i(land.height(1, 1) + 1, 0)
	data.load_changes({
		Vector2i(1, 1): good,
		Vector2i(2, 2): Vector2i(land.height(2, 2) + 9, 0),
		Vector2i(3, 3): Vector2i(land.height(3, 3), 7),
	})
	equal(data.changes(), {Vector2i(1, 1): good} as Dictionary[Vector2i, Vector2i], "only the good one")


func test_columns_belong_to_the_right_chunk() -> void:
	var data: TerrainData = TerrainData.new(IslandGenerator.new(1))
	equal(TerrainData.CHUNK, 32, "chunk size")
	var sent: Array[Vector2i] = _listen(data)
	for pair: Array in [
		[Vector2i(5, 5), Vector2i(0, 0)], [Vector2i(-5, 5), Vector2i(-1, 0)],
		[Vector2i(-31, -2), Vector2i(-1, -1)], [Vector2i(-34, 40), Vector2i(-2, 1)],
		[Vector2i(-66, -100), Vector2i(-3, -4)],
	]:
		var column: Vector2i = pair[0]
		sent.clear()
		data.set_column(column.x, column.y, data.height(column.x, column.y) + 1, 0)
		equal(sent, [pair[1]] as Array[Vector2i], "chunk of %s" % column)
		equal(TerrainData.chunk_at(column.x, column.y), pair[1], "chunk_at %s" % column)
	for pair: Array in [[-1, -1], [-32, -1], [-33, -2], [0, 0], [31, 0], [32, 1]]:
		equal(TerrainData.chunk_at(pair[0], pair[0]), Vector2i(pair[1], pair[1]), "corner %d" % pair[0])


## Walls between chunks are drawn from both sides, so a change on an edge redraws both.
func test_change_on_an_edge_announces_the_neighbor_too() -> void:
	var data: TerrainData = TerrainData.new(IslandGenerator.new(1))
	var sent: Array[Vector2i] = _listen(data)
	data.set_column(-1, 5, data.height(-1, 5) + 1, 0)
	equal(sent, [Vector2i(-1, 0), Vector2i(0, 0)] as Array[Vector2i], "one edge")
	sent.clear()
	data.set_column(-32, -32, data.height(-32, -32) + 1, 0)
	equal(sent, [Vector2i(-1, -1), Vector2i(-2, -1), Vector2i(-1, -2)] as Array[Vector2i], "corner")


func _listen(data: TerrainData) -> Array[Vector2i]:
	var sent: Array[Vector2i] = []
	data.chunk_changed.connect(func(chunk: Vector2i) -> void: sent.append(chunk))
	return sent


func _describe(spots: Array[PropSpot]) -> Array:
	return spots.map(func(spot: PropSpot) -> Array: return [spot.kind, spot.transform])


func _column_of(spot: PropSpot) -> Vector2i:
	return Vector2i(floori(spot.transform.origin.x), floori(spot.transform.origin.z))


func _height_at(land: IslandGenerator, point: Vector2) -> int:
	return land.height(floori(point.x), floori(point.y))


## A spot measured from the shore end of the dock: meters to its right, and meters out to sea.
func _in_dock(dock: Transform3D, across: float, along: float) -> Vector2:
	var spot: Vector3 = dock * Vector3(across, 0.0, -along)
	return Vector2(spot.x, spot.z)


## Every dry column that can be reached in steps of one block, which is all a jump can clear, and its height.
func _reachable(land: IslandGenerator, start: Vector2i) -> Dictionary[Vector2i, int]:
	var seen: Dictionary[Vector2i, int] = {start: land.height(start.x, start.y)}
	var open: Array[Vector2i] = [start]
	while not open.is_empty() and seen.size() < 20000:
		var column: Vector2i = open.pop_back()
		for side: Vector2i in SIDES:
			var next: Vector2i = column + side
			if seen.has(next):
				continue
			var height: int = land.height(next.x, next.y)
			if absi(height - seen[column]) <= 1 and height > 0:
				seen[next] = height
				open.append(next)
	return seen


## Searches outward from the end of the dock, trying the way toward the first stop first.
func _can_sail(land: IslandGenerator) -> bool:
	var goal: Vector2 = land.first_stop.center
	var start: Vector2i = Vector2i(_in_dock(land.dock_transform(), 0.0, Tuning.number("world.dock_length")).floor())
	var open: Array[Vector2i] = [start]
	var seen: Dictionary[Vector2i, bool] = {start: true}
	while not open.is_empty() and seen.size() < 200000:
		var column: Vector2i = open.pop_back()
		if not _has_room(land, column):
			continue
		if _near_land(land, column):
			return true
		var next: Array[Vector2i] = []
		for side: Vector2i in SIDES:
			if not seen.has(column + side):
				seen[column + side] = true
				next.append(column + side)
		next.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return goal.distance_squared_to(a) > goal.distance_squared_to(b))
		open.append_array(next)
	return false


func _has_room(land: IslandGenerator, middle: Vector2i) -> bool:
	for x: int in range(-6, 7):
		for z: int in range(-6, 7):
			if x * x + z * z <= 36 and land.height(middle.x + x, middle.y + z) > -3:
				return false
	return true


## Whether a swimmer leaving the ship here is within 40 m of the first stop.
func _near_land(land: IslandGenerator, column: Vector2i) -> bool:
	if land.first_stop.away(column) > 40.0:
		return false
	var ahead: Vector2 = Vector2(column).direction_to(land.first_stop.center)
	return range(1, 41).any(func(along: int) -> bool:
		return _height_at(land, Vector2(column) + ahead * along) > 0)
