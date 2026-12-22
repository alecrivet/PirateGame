extends TestCase
## Checks the drawn land block by block, and loading it around several places at once.

# Chunks are built on other threads, which take real time.
const REAL_TIME := true
const SHARDS := 4
const SEED: int = 3
## Beyond the last island, where the seabed is flat.
const FAR: Vector2i = Vector2i(200, 200)
const CHUNK := TerrainData.CHUNK
## Seconds to wait for land to load. A normal PC needs a fraction of this, but GitHub's machine is slow and
## runs eight tests at once. These tests check that land loads properly, not how fast.
const PATIENCE: float = 20.0

var data: TerrainData
var world: World


func before_each() -> void:
	data = TerrainData.new(IslandGenerator.new(SEED))


func after_each() -> void:
	if world != null:
		world.queue_free()
		world = null
		await get_tree().process_frame


func _open_world() -> void:
	world = World.new(SEED)
	add_child(world)


## Triangles as [middle, direction it faces], worked out from the corners alone.
func _triangles(shape: ChunkGeometry) -> Array[PackedVector3Array]:
	var found: Array[PackedVector3Array] = []
	for i: int in range(0, shape.faces.size(), 3):
		var a: Vector3 = shape.faces[i]
		var b: Vector3 = shape.faces[i + 1]
		var c: Vector3 = shape.faces[i + 2]
		# Godot's front faces run clockwise.
		found.append(PackedVector3Array([(a + b + c) / 3.0, (c - a).cross(b - a).normalized()]))
	return found


## How many triangles cover each side of each block, as (block, direction) to count.
func _block_sides(chunks: Array[Vector2i]) -> Dictionary[Array, int]:
	var sides: Dictionary[Array, int] = {}
	for chunk: Vector2i in chunks:
		var corner: Vector3 = Vector3(chunk.x, 0, chunk.y) * CHUNK
		for triangle: PackedVector3Array in _triangles(ChunkMesher.build(data, chunk)):
			var facing: Vector3i = Vector3i(triangle[1].round())
			var block: Vector3i = Vector3i((corner + triangle[0] - triangle[1] * 0.5).floor())
			var key: Array = [block, facing]
			sides[key] = sides.get(key, 0) + 1
	return sides


func test_flat_chunk_is_only_tops() -> void:
	var shape: ChunkGeometry = ChunkMesher.build(data, FAR)
	equal(shape.faces.size(), CHUNK * CHUNK * 6, "corners")
	for triangle: PackedVector3Array in _triangles(shape):
		if not triangle[1].is_equal_approx(Vector3.UP):
			check(false, "a side faces %s at %s" % [triangle[1], triangle[0]])
			return
	var sides: Dictionary[Array, int] = _block_sides([FAR])
	equal(sides.size(), CHUNK * CHUNK, "one top for each column")


## Every side between a block and the air is there exactly once, including where chunks meet.
func test_no_gaps_and_nothing_hidden() -> void:
	var chunks: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0)]
	data.set_column(0, 5, data.height(0, 5) + 6, IslandGenerator.Surface.ROCK)
	data.set_column(-1, 9, data.height(-1, 9) - 6, IslandGenerator.Surface.ROCK)
	var sides: Dictionary[Array, int] = _block_sides(chunks)
	var expected: int = 0
	for chunk: Vector2i in chunks:
		for x: int in range(chunk.x * CHUNK, (chunk.x + 1) * CHUNK):
			for z: int in range(chunk.y * CHUNK, (chunk.y + 1) * CHUNK):
				var top: int = data.height(x, z)
				expected += 1
				if sides.get([Vector3i(x, top - 1, z), Vector3i.UP], 0) != 2:
					check(false, "no top at %d, %d" % [x, z])
					return
				for side: Vector2i in TerrainData.SIDES:
					for y: int in range(data.height(x + side.x, z + side.y), top):
						expected += 1
						if sides.get([Vector3i(x, y, z), Vector3i(side.x, 0, side.y)], 0) != 2:
							check(false, "gap at %d, %d, %d toward %s" % [x, y, z, side])
							return
	equal(sides.size(), expected, "sides, with none hidden inside the land")


## The picture and the solid ground are the same shape, and light falls on the outside.
func test_picture_matches_solid_ground() -> void:
	var shape: ChunkGeometry = ChunkMesher.build(data, Vector2i(0, 0))
	var points: PackedVector3Array = shape.arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = shape.arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = shape.arrays[Mesh.ARRAY_COLOR]
	var order: PackedInt32Array = shape.arrays[Mesh.ARRAY_INDEX]
	equal(order.size(), shape.faces.size(), "corners")
	equal(colors.size(), points.size(), "colors")
	var triangles: Array[PackedVector3Array] = _triangles(shape)
	for i: int in order.size():
		if points[order[i]] != shape.faces[i] or not normals[order[i]].is_equal_approx(triangles[floori(i / 3.0)][1]):
			check(false, "corner %d differs" % i)
			return


func test_neighboring_blocks_differ_in_color() -> void:
	var colors: PackedColorArray = ChunkMesher.build(data, FAR).arrays[Mesh.ARRAY_COLOR]
	var different: int = 0
	for i: int in range(4, colors.size(), 4):
		different += 1 if colors[i] != colors[i - 4] else 0
	check(different > CHUNK * CHUNK * 0.8, "only %d blocks differ from the one before" % different)


func test_two_places_load_at_once() -> void:
	_open_world()
	var places: Array[Vector3] = []
	for island: Island in [data.generator.map.home, data.generator.first_stop]:
		places.append(Vector3(island.center.x, 0, island.center.y))
	check(not world.is_ready_at(places[1]), "nothing is there yet")
	world.set_anchors(places)
	check(await until(func() -> bool: return world.is_ready_at(places[0]) and world.is_ready_at(places[1]), PATIENCE),
			"both ready")
	check(world.streamer.is_in_group(&"loading"), "neither waited for the other's land to finish")
	check(await until(func() -> bool: return not world.streamer.is_in_group(&"loading"), PATIENCE), "finishes loading")


func test_leaving_a_place_unloads_it() -> void:
	_open_world()
	var near_place: Vector3 = Vector3(3200, 0, 0)
	var far_place: Vector3 = Vector3(6400, 0, 0)
	world.set_anchors([near_place, far_place])
	check(await until(func() -> bool: return world.is_ready_at(near_place) and world.is_ready_at(far_place), PATIENCE), "ready")
	world.set_anchors([near_place])
	check(await until(func() -> bool: return not world.streamer.is_in_group(&"loading"), PATIENCE), "finishes")
	check(not world.is_ready_at(far_place), "gone")
	check(world.is_ready_at(near_place), "still here")
	var reach: float = Tuning.number("world.draw_chunks") + 1.0
	for chunk: Vector2i in world.streamer.loaded_chunks():
		check(Vector2(chunk - Vector2i(100, 0)).length() <= reach, "%s is still loaded" % chunk)


## The top of the solid ground at a column, felt with a ray.
func _felt_height(x: int, z: int) -> float:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var from: Vector3 = Vector3(x + 0.5, 100.0, z + 0.5)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 200.0)
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(ray)
	return (hit["position"] as Vector3).y if hit.has("position") else NAN


func test_changed_column_redraws() -> void:
	_open_world()
	var place: Vector3 = Vector3(FAR.x + 0.5, 0, FAR.y + 0.5) * CHUNK
	world.set_anchors([place])
	check(await until(func() -> bool: return not world.streamer.is_in_group(&"loading"), PATIENCE), "loaded")
	var shown: Array[Vector2i] = []
	world.streamer.chunk_shown.connect(func(chunk: Vector2i) -> void: shown.append(chunk))
	var corner: Vector2i = FAR * CHUNK
	var before: float = await _felt_height(corner.x, corner.y + 5)
	world.terrain.set_column(corner.x + 9, corner.y + 9, roundi(before) + 4, IslandGenerator.Surface.ROCK)
	check(await until(func() -> bool: return shown.size() >= 1, PATIENCE), "redrawn")
	await wait(0.2)
	equal(shown, [FAR] as Array[Vector2i], "only its own chunk")
	near(await _felt_height(corner.x + 9, corner.y + 9), before + 4.0, 0.01, "new height")
	shown.clear()
	world.terrain.set_column(corner.x, corner.y + 5, roundi(before) + 4, IslandGenerator.Surface.ROCK)
	check(await until(func() -> bool: return shown.size() >= 2, PATIENCE), "both redrawn")
	check(shown.has(FAR) and shown.has(FAR + Vector2i.LEFT), "the edge's neighbor too, got %s" % [shown])
	near(await _felt_height(corner.x, corner.y + 5), before + 4.0, 0.01, "new height at the edge")


## A change made while its chunk is being built must not be lost.
func test_changes_while_loading_are_kept() -> void:
	_open_world()
	var corner: Vector2i = FAR * CHUNK
	world.set_anchors([Vector3(corner.x + 16, 0, corner.y + 16)])
	var before: int = world.terrain.height(corner.x + 3, corner.y + 3)
	for step: int in 8:
		world.terrain.set_column(corner.x + 3, corner.y + 3, before + 1 + step, IslandGenerator.Surface.GRASS)
		await get_tree().process_frame
	check(await until(func() -> bool: return not world.streamer.is_in_group(&"loading"), PATIENCE), "finishes")
	near(await _felt_height(corner.x + 3, corner.y + 3), before + 8.0, 0.01, "the last change")


## Closing the game while threads are busy must not crash.
func test_closing_while_loading() -> void:
	_open_world()
	world.set_anchors([Vector3.ZERO, Vector3(5000, 0, 5000)])
	await get_tree().process_frame
	await get_tree().process_frame
	world.queue_free()
	world = null
	await wait(0.3)
	check(true, "still running")


## Ready has to mean ready: a player put down at that moment stands, and walks over chunk edges smoothly.
func test_player_stands_as_soon_as_it_is_ready() -> void:
	_open_world()
	var place: Vector3 = Vector3(FAR.x * CHUNK + 16.5, -12.0, FAR.y * CHUNK + 16.5)
	place.y = world.terrain.height(floori(place.x), floori(place.z))
	var motor: PlayerMotor = PlayerMotor.new()
	motor.water_height = func(_at: Vector3) -> float: return -100.0
	add_child(motor)
	motor.place(place + Vector3.UP * 0.05)
	world.set_anchors([place])
	while not world.is_ready_at(place):
		await get_tree().physics_frame
	var input: MoveInput = MoveInput.new()
	input.direction.x = 1.0
	input.run = true
	var lowest: float = INF
	var highest: float = -INF
	for step: int in 180:
		motor.step(input, 0.0, 1.0 / 60.0)
		lowest = minf(lowest, motor.position.y)
		highest = maxf(highest, motor.position.y)
		await get_tree().physics_frame
	near(motor.position.x - place.x, 21.0, 1.0, "ran for 3 s, into the next chunk")
	check(lowest > place.y - 0.05 and highest < place.y + 0.1, "stayed level: %f to %f" % [lowest - place.y, highest - place.y])
	motor.queue_free()


func test_world_is_the_ground_the_game_expects() -> void:
	_open_world()
	equal(world.dock_transform(), data.generator.dock_transform(), "dock")
	var berth: Vector2 = world.berth_position(5.0)
	check(not world.is_blocked(berth, 1.5), "a ship floats at its berth")
	var dock: Vector3 = world.dock_transform() * Vector3(0, 0, -5)
	check(world.is_blocked(Vector2(dock.x, dock.z), 0.5), "the dock is in the way")
	check(world.is_blocked(data.generator.map.home.center, 0.5), "so is an island")
	var floor_height: int = world.terrain.height(FAR.x * CHUNK, FAR.y * CHUNK)
	var sea: Vector2 = Vector2(FAR * CHUNK) + Vector2(0.5, 0.5)
	check(not world.is_land(sea, -floor_height - 0.5), "clears the seabed")
	check(world.is_land(sea, -floor_height + 0.5), "touches the seabed")
	var spawn: Vector3 = world.dock_spawn().origin
	check(await until(func() -> bool: return world.is_ready_at(spawn), PATIENCE), "the dock loads without being asked")
