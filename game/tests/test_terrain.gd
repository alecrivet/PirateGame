extends TestCase
## Measures the finished columns, block by block, the way a player or a ship would meet them.

const SHARDS := 2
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
	equal(first.island_centers(), again.island_centers(), "centers")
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


func test_islands_have_the_right_size() -> void:
	for world_seed: int in range(1, SEEDS + 1):
		var land: IslandGenerator = IslandGenerator.new(world_seed)
		var centers: Array[Vector2] = land.island_centers()
		equal(centers.size(), 2, "seed %d islands" % world_seed)
		var apart: float = centers[0].distance_to(centers[1])
		check(apart >= 380.0 and apart <= 420.0, "seed %d: centers %.1f m apart" % [world_seed, apart])
		for i: int in centers.size():
			var title: String = "seed %d island %d" % [world_seed, i + 1]
			var columns: Dictionary[Vector2i, int] = _island(land, centers[i])
			var narrowest: float = INF
			var widest: float = 0.0
			for step: int in 12:
				var width: float = _width(columns, Vector2.from_angle(PI * step / 12.0))
				narrowest = minf(narrowest, width)
				widest = maxf(widest, width)
			check(narrowest >= 60.0 and widest <= 120.0,
					"%s is %.0f to %.0f m wide" % [title, narrowest, widest])
			var peak: int = columns.values().max() if not columns.is_empty() else 0
			check(peak >= 8 and peak <= 20, "%s is %d m tall" % [title, peak])


## Each island should have a beach to land on, some green, and some bare rock.
func test_islands_have_every_surface() -> void:
	for world_seed: int in range(1, SEEDS + 1):
		var land: IslandGenerator = IslandGenerator.new(world_seed)
		for center: Vector2 in land.island_centers():
			var columns: Dictionary[Vector2i, int] = _island(land, center)
			var counts: PackedInt32Array = [0, 0, 0]
			for column: Vector2i in columns:
				counts[land.surface(column.x, column.y)] += 1
			for kind: String in IslandGenerator.Surface:
				var share: float = counts[IslandGenerator.Surface[kind]] / float(columns.size())
				check(share > 0.03 and share < 0.8, "seed %d at %s: %.0f%% %s" % [
						world_seed, center, share * 100.0, kind])


## Open sea is anywhere between the islands that is 30 m or more from the nearest land.
func test_open_sea_between_the_islands_is_deep() -> void:
	for world_seed: int in range(1, SEEDS + 1):
		var land: IslandGenerator = IslandGenerator.new(world_seed)
		var from: Vector2 = land.island_centers()[0]
		var to: Vector2 = land.island_centers()[1]
		var columns: Array[Vector2i] = _island(land, from).keys() + _island(land, to).keys()
		var ahead: Vector2 = from.direction_to(to)
		var shallow: int = 0
		for along: int in range(0, int(from.distance_to(to)), 2):
			for side: int in range(-70, 71, 2):
				var spot: Vector2 = from + ahead * along + ahead.orthogonal() * side
				if _height_at(land, spot) <= -6:
					continue
				shallow += 1
				# Land is nearly always straight ahead, which is much quicker to check.
				var toward: Vector2 = spot.direction_to(from if along < 200 else to)
				var is_near: bool = (
						range(0, 30, 2).any(func(away: int) -> bool: return _height_at(land, spot + toward * away) > 0)
						or columns.any(func(column: Vector2i) -> bool: return spot.distance_to(column) < 30.0))
				check(is_near, "seed %d: only %d m deep at %s" % [world_seed, -_height_at(land, spot), spot])
		check(shallow > 500, "seed %d: the search missed the islands" % world_seed)


func test_dock_joins_land_to_deep_water() -> void:
	for world_seed: int in range(1, SEEDS + 1):
		var land: IslandGenerator = IslandGenerator.new(world_seed)
		var centers: Array[Vector2] = land.island_centers()
		var dock: Transform3D = land.dock_transform()
		var title: String = "seed %d dock " % world_seed
		check(dock.basis.is_equal_approx(dock.basis.orthonormalized()) and dock.basis.y == Vector3.UP,
				title + "stands level and full size")
		var out: Vector2 = Vector2(-dock.basis.z.x, -dock.basis.z.z)
		var start: Vector2 = Vector2(dock.origin.x, dock.origin.z)
		check(out.dot(start.direction_to(centers[1])) > 0.95, title + "faces island two")
		check(start.distance_to(centers[0]) < 60.0, title + "belongs to island one")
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
func test_sloop_can_sail_from_the_dock_to_island_two() -> void:
	for world_seed: int in range(1, SEEDS + 1):
		var land: IslandGenerator = IslandGenerator.new(world_seed)
		check(_can_sail(land), "seed %d: no way through" % world_seed)


## Steps of one block, which is all a jump can clear.
func test_player_can_walk_inland_from_the_dock() -> void:
	for world_seed: int in range(1, SEEDS + 1):
		var land: IslandGenerator = IslandGenerator.new(world_seed)
		var start: Vector2i = Vector2i(_in_dock(land.dock_transform(), 0.0, -1.5).floor())
		var open: Array[Vector2i] = [start]
		var seen: Dictionary[Vector2i, bool] = {start: true}
		var highest: int = 0
		while not open.is_empty():
			var column: Vector2i = open.pop_back()
			var height: int = land.height(column.x, column.y)
			highest = maxi(highest, height)
			for side: Vector2i in SIDES:
				var next: Vector2i = column + side
				var rise: int = land.height(next.x, next.y) - height
				if not seen.has(next) and absi(rise) <= 1 and height + rise > 0:
					seen[next] = true
					open.append(next)
		check(seen.size() > 1500 and highest >= 5,
				"seed %d: only %d columns up to %d m can be reached" % [world_seed, seen.size(), highest])


func test_props_stand_on_the_ground() -> void:
	var counts: Dictionary[StringName, int] = {}
	for world_seed: int in range(1, SEEDS + 1):
		var land: IslandGenerator = IslandGenerator.new(world_seed)
		var dock: Transform3D = land.dock_transform()
		var on_island: PackedInt32Array = [0, 0]
		for i: int in 2:
			var center: Vector2i = Vector2i(land.island_centers()[i])
			var middle: Vector2i = TerrainData.chunk_at(center.x, center.y)
			var spots: Array[PropSpot] = []
			for x: int in range(-3, 4):
				for z: int in range(-3, 4):
					var chunk: Vector2i = middle + Vector2i(x, z)
					for spot: PropSpot in land.props(chunk):
						var column: Vector2i = _column_of(spot)
						equal(TerrainData.chunk_at(column.x, column.y), chunk, "seed %d chunk" % world_seed)
						spots.append(spot)
			on_island[i] = spots.size()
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
					check(other == spot or other.transform.origin.distance_to(spot.transform.origin) > 1.2,
							title + "touches another")
		check(on_island[0] >= 15 and on_island[1] >= 15 and on_island[0] < 200 and on_island[1] < 200,
				"seed %d has %s props" % [world_seed, on_island])
	for kind: StringName in counts:
		check(ResourceLoader.exists("res://assets/models/%s.glb" % kind), "no model for %s" % kind)
	for kind: StringName in [&"palm_1", &"palm_2", &"palm_3", &"rock_1", &"rock_2", &"rock_3", &"barrel", &"crate"]:
		check(counts.has(kind), "%s is never used" % kind)


func test_column_can_change_by_eight_and_no_more() -> void:
	var land: IslandGenerator = IslandGenerator.new(1)
	for column: Vector2i in [Vector2i(0, 0), Vector2i(-20, -7), Vector2i(200, 200)]:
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
		check(not fresh.set_column(column.x, column.y, original, 3), "an unknown surface is refused")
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


## Every column above the sea that can be reached from a center without getting wet.
func _island(land: IslandGenerator, center: Vector2) -> Dictionary[Vector2i, int]:
	var start: Vector2i = Vector2i(center.floor())
	var columns: Dictionary[Vector2i, int] = {}
	if land.height(start.x, start.y) <= 0:
		return columns
	columns[start] = land.height(start.x, start.y)
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		var column: Vector2i = open.pop_back()
		for side: Vector2i in SIDES:
			var next: Vector2i = column + side
			if not columns.has(next):
				var height: int = land.height(next.x, next.y)
				if height > 0:
					columns[next] = height
					open.append(next)
	return columns


func _width(columns: Dictionary[Vector2i, int], direction: Vector2) -> float:
	var low: float = INF
	var high: float = -INF
	for column: Vector2i in columns:
		var along: float = direction.dot(column)
		low = minf(low, along)
		high = maxf(high, along)
	return high - low + 1.0


## Searches outward from the end of the dock, trying the way toward island two first.
func _can_sail(land: IslandGenerator) -> bool:
	var goal: Vector2 = land.island_centers()[1]
	var start: Vector2i = Vector2i(_in_dock(land.dock_transform(), 0.0, Tuning.number("world.dock_length")).floor())
	var open: Array[Vector2i] = [start]
	var seen: Dictionary[Vector2i, bool] = {start: true}
	while not open.is_empty() and seen.size() < 200000:
		var column: Vector2i = open.pop_back()
		if not _has_room(land, column):
			continue
		if _near_land(land, column, goal):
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


## Whether a swimmer leaving the ship here is within 20 m of island two.
func _near_land(land: IslandGenerator, column: Vector2i, center: Vector2) -> bool:
	if center.distance_to(column) > 90.0:
		return false
	var ahead: Vector2 = Vector2(column).direction_to(center)
	return range(1, 21).any(func(along: int) -> bool:
		return _height_at(land, Vector2(column) + ahead * along) > 0)
