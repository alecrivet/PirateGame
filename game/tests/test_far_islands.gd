extends TestCase
## Whole islands drawn in large blocks, out to the horizon.

# They're built on other threads, which take real time.
const REAL_TIME := true
const SEED: int = 3

var world: World


func before_each() -> void:
	world = World.new(SEED)
	add_child(world)


func after_each() -> void:
	world.queue_free()
	await get_tree().process_frame


## Without a camera nobody is looking, so the test says from where.
func _look_from(eye: Vector2) -> bool:
	return await until(func() -> bool:
		world.far.show_from(eye)
		return not world.far.is_in_group(ChunkStreamer.LOADING_GROUP), 30.0)


func test_every_island_in_sight_is_drawn_and_no_other() -> void:
	var map: IslandMap = world.terrain.generator.map
	for eye: Vector2 in [Vector2.ZERO, Vector2(2600, -900)]:
		check(await _look_from(eye), "finishes")
		var drawn: Array[Island] = world.far.drawn_islands()
		check(drawn.size() > 10, "%d islands in sight of %s" % [drawn.size(), eye])
		for island: Island in map.near(eye, Tuning.number("world.far_distance")):
			check(drawn.has(island), "%s is missing" % island.title)
		for island: Island in drawn:
			check(island.away(eye) <= Tuning.number("world.far_distance") * FarIslands.SLACK, "%s is too far" % island.title)


func test_the_dock_has_an_island_to_sail_to_in_sight() -> void:
	var dock: Vector3 = world.dock_spawn().origin
	check(await _look_from(Vector2(dock.x, dock.z)), "finishes")
	check(world.far.drawn_islands().has(world.terrain.generator.first_stop), "the first stop is on the horizon")


## Blocks of both sizes in one place would flicker.
func test_real_blocks_take_over_up_close() -> void:
	check(await until(func() -> bool: return not world.streamer.is_in_group(&"loading"), 30.0), "chunks load")
	var dock: Vector3 = world.dock_spawn().origin
	var here: Vector2i = TerrainData.chunk_at(floori(dock.x), floori(dock.z))
	check(await _look_from(Vector2(dock.x, dock.z)), "finishes")
	var loaded: Array[Vector2i] = world.streamer.loaded_chunks()
	for x: int in range(-40, 41):
		for z: int in range(-40, 41):
			var chunk: Vector2i = here + Vector2i(x, z)
			if world.far.leaves_out(chunk) != loaded.has(chunk):
				check(false, "chunk %s is drawn twice or not at all" % chunk)
	world.set_anchors([])
	check(await until(func() -> bool: return world.streamer.loaded_chunks().is_empty(), 5.0), "chunks unload")
	world.far.show_from(Vector2(dock.x, dock.z))
	check(not world.far.leaves_out(here), "far blocks are back")


func test_shape_follows_the_land() -> void:
	var land: IslandGenerator = world.terrain.generator
	var block: int = int(Tuning.number("world.far_block"))
	for island: Island in [land.map.home, land.first_stop]:
		var points: PackedVector3Array = FarIslandMesher.build(land, island, block)[Mesh.ARRAY_VERTEX]
		var corner: Vector2i = FarIslandMesher.corner(island)
		var tallest: float = 0.0
		for i: int in range(0, points.size(), 4):
			tallest = maxf(tallest, points[i].y)
			# Tops only: all four corners are level.
			if points[i].y == points[i + 1].y and points[i].y == points[i + 2].y:
				var column: Vector2i = corner + Vector2i(int(points[i].x), int(points[i].z)) + Vector2i.ONE * (block / 2)
				if land.height(column.x, column.y) != int(points[i].y):
					check(false, "%s at %s is %d m high" % [island.title, column, int(points[i].y)])
		check(tallest > island.peak * 0.4, "%s is %.0f m tall" % [island.title, tallest])
