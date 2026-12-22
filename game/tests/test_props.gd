extends TestCase
## Checks what stands on the islands: that it's drawn, solid, on the ground, and comes and goes with the land.

# Chunks are built on other threads, which take real time.
const REAL_TIME := true
const SHARDS := 6
const SEED: int = 3
const CHUNK := TerrainData.CHUNK
## Seconds to wait for land to load. Plenty, because GitHub's machine is slow and runs eight tests at once.
const PATIENCE: float = 20.0
const GOOD: String = '{"idol": {"model": "crate", "wide": false, "solid": [{"shape": "box", "size": [1.0, 2.0, 1.0], "at": [0.0, 0.0, 0.0]}]}}'

var world: World
var motor: PlayerMotor
var _land: IslandGenerator = null


func after_each() -> void:
	if motor != null:
		motor.queue_free()
		motor = null
	if world != null:
		world.queue_free()
		world = null
	await get_tree().process_frame


## Opens a world with land loaded around these places.
func _open_world(places: Array[Vector3]) -> void:
	world = World.new(SEED)
	add_child(world)
	world.set_anchors(places)
	check(await _settled(), "finishes loading")


func _settled() -> bool:
	# The land notices on the next frame, which starts after this signal.
	await get_tree().process_frame
	await get_tree().process_frame
	return await until(func() -> bool: return not world.streamer.is_in_group(&"loading"), PATIENCE)


## In the middle of the island with the dock, or of the nearest other one with anything on it.
func _center(which: int) -> Vector3:
	if _land == null:
		_land = IslandGenerator.new(SEED)
	var home: Vector2 = _land.map.home.center
	var islands: Array[Island] = _land.map.islands.filter(func(i: Island) -> bool: return not i.kind.props.is_empty())
	islands.sort_custom(func(a: Island, b: Island) -> bool: return a.center.distance_to(home) < b.center.distance_to(home))
	return Vector3(islands[which].center.x, 0, islands[which].center.y)


## The first prop whose name starts like this, on this island, as [chunk, index, spot]. The land must be loaded.
func _find(start: String, chunks: Array[Vector2i]) -> Array:
	for chunk: Vector2i in chunks:
		var spots: Array[PropSpot] = world.streamer.props_in(chunk)
		for i: int in spots.size():
			if spots[i].kind.begins_with(start):
				return [chunk, i, spots[i]]
	check(false, "there is no %s" % start)
	return []


func _solid_chunks() -> Array[Vector2i]:
	return world.streamer.loaded_chunks().filter(func(c: Vector2i) -> bool: return world.streamer.is_solid(c))


func _group(chunk: Vector2i) -> PropGroup:
	return world.island_props._groups.get(chunk)


## Where every prop in a chunk is drawn. Without a window Godot forgets the places it was given, but not how many.
func _drawn(chunk: Vector2i) -> Array[Vector3]:
	var found: Array[Vector3] = []
	if _group(chunk) != null:
		var count: int = 0
		for node: MultiMeshInstance3D in _group(chunk).find_children("*", "MultiMeshInstance3D", true, false):
			count += node.multimesh.instance_count
		for spot: PropSpot in _group(chunk)._spots:
			found.append(spot.transform.origin)
		equal(count, found.size(), "pictures in %s" % chunk)
	return found


func _is_drawn_at(chunk: Vector2i, at: Vector3) -> bool:
	return _drawn(chunk).any(func(p: Vector3) -> bool: return p.distance_to(at) < 0.01)


## True if a ray through the middle of a prop, a little above its foot, meets something solid.
func _is_solid_at(spot: PropSpot) -> bool:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var middle: Vector3 = spot.transform.origin + Vector3.UP * 0.4
	for side: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(middle + side * 1.4, middle)
		var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.has("collider") and (hit["collider"] as Node).get_parent() is PropGroup:
			return true
	return false


# --- The data ---

func test_mistakes_in_the_data_are_found() -> void:
	equal(PropCatalog.check_text(FileAccess.get_file_as_string(PropCatalog.PATH)), "", "the real file")
	equal(PropCatalog.check_text(GOOD), "", "a good entry")
	var mistakes: Dictionary[String, Array] = {
		"no \"wide\"": ['"wide": false, ', ''],
		"unknown setting called \"heavy\"": ['"wide"', '"heavy": true, "wide"'],
		"no model called \"crat\"": ['"crate"', '"crat"'],
		"must have a single part": ['"crate"', '"sloop"'],
		"true or false": ['false', '0'],
		"can't have the shape \"ball\"": ['"box"', '"ball"'],
		"three numbers": ['[0.0, 0.0, 0.0]', '[0.0, 0.0]'],
		"more than zero": ['[1.0, 2.0, 1.0]', '[1.0, 0.0, 1.0]'],
		"as deep as it is wide": ['"box", "size": [1.0, 2.0, 1.0]', '"cylinder", "size": [1.0, 2.0, 1.5]'],
		"unknown setting called \"turn\"": ['"at"', '"turn": 1.0, "at"'],
		"not valid JSON": ['{"idol"', '{idol'],
	}
	for words: String in mistakes:
		var broken: String = GOOD.replace(mistakes[words][0], mistakes[words][1])
		check(PropCatalog.check_text(broken).contains(words), "%s: got \"%s\"" % [words, PropCatalog.check_text(broken)])


## A solid piece that sticks out would stop people in thin air.
func test_solid_pieces_fit_the_models() -> void:
	for kind: PropKind in PropCatalog.kinds().values():
		var box: AABB = kind.mesh.get_aabb().grow(0.05)
		check(kind.mesh.get_surface_count() > 0, "%s has a mesh" % kind.id)
		for part: PropKind.Part in kind.solid:
			var size: Vector3 = part.shape.get_debug_mesh().get_aabb().size
			check(box.encloses(AABB(part.middle - size / 2.0, size)), "%s sticks out at %s" % [kind.id, part.middle])


func test_everything_on_any_kind_of_island_is_known() -> void:
	for island: IslandKind in IslandCatalog.main().kinds.values():
		for prop: IslandProp in island.props:
			check(PropCatalog.kinds().has(prop.model), "%s: %s isn't in props.json" % [island.id, prop.model])
	for cargo: StringName in IslandGenerator.CARGO.values():
		check(PropCatalog.kinds().has(cargo), "%s isn't in props.json" % cargo)


# --- On the ground ---

func test_props_follow_the_ground() -> void:
	var data: TerrainData = TerrainData.new(IslandGenerator.new(SEED))
	var tried: Dictionary[bool, int] = {}
	for x: int in range(-2, 3):
		for z: int in range(-2, 3):
			var chunk: Vector2i = Vector2i(x, z)
			var before: Array[PropSpot] = data.generator.props(chunk)
			var untouched: Array[PropSpot] = PropGround.props(data, chunk)
			for i: int in before.size():
				var spot: PropSpot = before[i]
				var at: Vector3 = spot.transform.origin
				var title: String = "%s at %s" % [spot.kind, at]
				equal(untouched[i].transform, spot.transform, title + " stands where the seed says")
				var wide: bool = PropCatalog.kind(spot.kind).wide
				tried[wide] = tried.get(wide, 0) + 1
				var column: Vector2i = Vector2i(floori(at.x), floori(at.z))
				var ground: int = data.height(column.x, column.y)
				data.set_column(column.x + 1, column.y, ground - 2, IslandGenerator.Surface.SAND)
				near(PropGround.props(data, chunk)[i].transform.origin.y, ground - (2 if wide else 0), 0.0, title + " when dug beside")
				data.set_column(column.x, column.y, ground - 3, IslandGenerator.Surface.SAND)
				near(PropGround.props(data, chunk)[i].transform.origin.y, ground - 3, 0.0, title + " when dug under")
				data.load_changes({})
	check(tried.get(true, 0) > 3 and tried.get(false, 0) > 3, "tried both sorts: %s" % tried)


func test_digging_moves_what_is_drawn_and_solid() -> void:
	await _open_world([_center(0)])
	var found: Array = _find("palm", _solid_chunks())
	var spot: PropSpot = found[2]
	var at: Vector3 = spot.transform.origin
	check(_is_drawn_at(found[0], at), "drawn")
	check(await _is_solid_at(spot), "solid")
	world.terrain.set_column(floori(at.x), floori(at.z), roundi(at.y) - 3, IslandGenerator.Surface.SAND)
	check(await _settled(), "rebuilt")
	check(_is_drawn_at(found[0], at + Vector3.DOWN * 3.0) and not _is_drawn_at(found[0], at), "drawn 3 m lower")
	var lower: PropSpot = world.streamer.props_in(found[0])[found[1]]
	equal(lower.transform.origin, at + Vector3.DOWN * 3.0, "the same place in the list")


# --- Loading ---

func test_both_islands_have_props_and_only_near_ones_are_solid() -> void:
	await _open_world([_center(0), _center(1)])
	for island: int in 2:
		var middle: Vector2i = TerrainData.chunk_at(floori(_center(island).x), floori(_center(island).z))
		var drawn: int = 0
		var expected: int = 0
		for x: int in range(-3, 4):
			for z: int in range(-3, 4):
				var chunk: Vector2i = middle + Vector2i(x, z)
				drawn += _drawn(chunk).size()
				expected += world.terrain.generator.props(chunk).size()
				if _group(chunk) != null:
					equal(_group(chunk).is_solid(), world.streamer.is_solid(chunk), "%s is as solid as its ground" % chunk)
		equal(drawn, expected, "all drawn on island %d" % (island + 1))
		check(drawn >= 15, "island %d isn't bare" % (island + 1))


func test_props_leave_and_return_with_their_land() -> void:
	await _open_world([_center(0)])
	var found: Array = _find("palm", _solid_chunks())
	var chunk: Vector2i = found[0]
	# Four chunks off: still in sight, but not close enough to be solid.
	world.set_anchors([_center(0) + Vector3(5 * CHUNK, 0, 0)])
	check(await _settled(), "moved on")
	check(_group(chunk) != null and not _group(chunk).is_solid(), "in sight, not solid")
	world.set_anchors([Vector3(6400, 0, 0)])
	check(await _settled(), "far away")
	equal(world.island_props._groups.size(), 0, "groups left behind")
	equal(world.island_props.get_child_count(), 0, "nodes left behind")
	world.set_anchors([_center(0)])
	check(await _settled(), "back")
	check(_is_drawn_at(chunk, (found[2] as PropSpot).transform.origin), "drawn again")
	check(await _is_solid_at(found[2]), "solid again")


func test_a_hidden_prop_stays_away() -> void:
	await _open_world([_center(0)])
	var found: Array = _find("palm", _solid_chunks())
	var chunk: Vector2i = found[0]
	var at: Vector3 = (found[2] as PropSpot).transform.origin
	var before: int = _drawn(chunk).size()
	world.island_props.set_prop_hidden(chunk, found[1], true)
	check(not _is_drawn_at(chunk, at) and not await _is_solid_at(found[2]), "gone")
	equal(_drawn(chunk).size(), before - 1, "only that one")
	world.set_anchors([Vector3(6400, 0, 0)])
	check(await _settled(), "far away")
	world.set_anchors([_center(0)])
	check(await _settled(), "back")
	check(not _is_drawn_at(chunk, at), "still gone after coming back")
	equal(world.streamer.props_in(chunk)[found[1]].transform.origin, at, "the others keep their names")
	world.island_props.set_prop_hidden(chunk, found[1], false)
	check(_is_drawn_at(chunk, at) and await _is_solid_at(found[2]), "back again")


## Stands in for opening a world with another seed: swaps the generator, drops all land and loads it again.
func _change_seed(world_seed: int) -> void:
	world.island_props.forget_hidden()
	world.terrain.generator = IslandGenerator.new(world_seed)
	world.streamer._copy = null
	for chunk: Vector2i in world.streamer.loaded_chunks():
		world.streamer._drop(chunk)
	# What is being built now is for the old seed, so it has to be built again.
	for chunk: Vector2i in world.streamer._jobs:
		world.streamer._changed[chunk] = true
	world.streamer._plan()


func _check_props_match(world_seed: int) -> void:
	var land: IslandGenerator = IslandGenerator.new(world_seed)
	var count: int = 0
	for chunk: Vector2i in world.streamer.loaded_chunks():
		var expected: Array = land.props(chunk).map(func(s: PropSpot) -> Vector3: return s.transform.origin)
		equal(Array(_drawn(chunk)), expected, "seed %d, %s" % [world_seed, chunk])
		count += expected.size()
	check(count > 15, "seed %d has %d props" % [world_seed, count])
	equal(world.island_props.get_child_count(), world.island_props._groups.size(), "no leftovers")


func test_another_seed_brings_its_own_props() -> void:
	await _open_world([_center(0)])
	world.island_props.set_prop_hidden(Vector2i.ZERO, 0, true)
	_change_seed(7)
	equal(world.island_props._groups.size(), 0, "all gone at once")
	check(await _settled(), "loaded again")
	_check_props_match(7)
	# Again, while threads are still busy with the last one.
	_change_seed(9)
	await get_tree().process_frame
	await get_tree().process_frame
	check(not world.streamer._jobs.is_empty(), "still building")
	_change_seed(SEED)
	check(await _settled(), "loaded once more")
	_check_props_match(SEED)


func test_switched_off_there_are_none() -> void:
	await _open_world([_center(0)])
	var chunk: Vector2i = _find("palm", _solid_chunks())[0]
	world.show_island_props(false)
	await get_tree().process_frame
	equal(world.island_props.get_child_count(), 0, "all gone")
	world.terrain.set_column(chunk.x * CHUNK + 9, chunk.y * CHUNK + 9, 5, IslandGenerator.Surface.ROCK)
	check(await _settled(), "rebuilt")
	equal(world.island_props.get_child_count(), 0, "still none after digging")
	world.show_island_props(true)
	check(_group(chunk) != null and _group(chunk).is_solid(), "back, and solid")


# --- Walking ---

## Lets a player walk in a straight line, and returns the nearest they came to a place, seen from above.
func _walk(from: Vector3, to: Vector3, seconds: float) -> float:
	if motor == null:
		motor = PlayerMotor.new()
		motor.water_height = func(_at: Vector3) -> float: return -100.0
		add_child(motor)
	motor.place(from)
	var input: MoveInput = MoveInput.new()
	input.direction = Vector2(to.x - from.x, to.z - from.z).normalized()
	var nearest: float = INF
	for step: int in int(seconds * 60.0):
		motor.step(input, 0.0, 1.0 / 60.0)
		nearest = minf(nearest, Vector2(motor.position.x - to.x, motor.position.z - to.z).length())
		await get_tree().physics_frame
	return nearest


## Straight at the middle, from every side where the ground is level.
func test_nobody_walks_through_anything() -> void:
	await _open_world([_center(0)])
	var tried: Dictionary[StringName, int] = {}
	for chunk: Vector2i in _solid_chunks():
		for spot: PropSpot in world.streamer.props_in(chunk):
			if tried.get(spot.kind, 0) >= 2:
				continue
			var at: Vector3 = spot.transform.origin
			for side: Vector2i in TerrainData.SIDES:
				var is_level: bool = true
				for away: int in 4:
					is_level = is_level and world.terrain.height(floori(at.x) + side.x * away, floori(at.z) + side.y * away) == roundi(at.y)
				if not is_level or tried.get(spot.kind, 0) >= 2:
					continue
				tried[spot.kind] = tried.get(spot.kind, 0) + 1
				var nearest: float = await _walk(at + Vector3(side.x, 0.0, side.y) * 2.5 + Vector3.UP * 0.05, at, 0.9)
				check(nearest > 0.35, "walked %.2f m from the middle of %s at %s, from %s" % [nearest, spot.kind, at, side])
	check(tried.size() >= 4, "tried %s" % tried)


## Props can come back, or rise with the ground, right where someone is standing.
func test_nobody_gets_stuck_when_props_return() -> void:
	await _open_world([_center(0)])
	motor = PlayerMotor.new()
	motor.water_height = func(_at: Vector3) -> float: return -100.0
	add_child(motor)
	var tried: Dictionary[StringName, int] = {}
	for chunk: Vector2i in _solid_chunks():
		for spot: PropSpot in world.streamer.props_in(chunk):
			if tried.has(spot.kind):
				continue
			tried[spot.kind] = 1
			for aside: Vector3 in [Vector3(0.1, 0, 0.05)]:
				world.show_island_props(false)
				await get_tree().physics_frame
				await get_tree().physics_frame
				var at: Vector3 = spot.transform.origin + aside
				at.y = world.terrain.height(floori(at.x), floori(at.z))
				motor.place(at + Vector3.UP * 0.05)
				for step: int in 10:
					world.set_anchors([motor.position])
					motor.step(MoveInput.new(), 0.0, 1.0 / 60.0)
					await get_tree().physics_frame
				world.show_island_props(true)
				var title: String = "%s, %s from its middle" % [spot.kind, aside]
				for step: int in 30:
					world.set_anchors([motor.position])
					motor.step(MoveInput.new(), 0.0, 1.0 / 60.0)
					await get_tree().physics_frame
				var ended: Vector3 = motor.position
				var ground: int = world.terrain.height(floori(ended.x), floori(ended.z))
				check(ended.y > ground - 0.1, title + ": under the ground")
				check(ended.distance_to(at) < 0.1, title + ": pushed %s" % (ended - at))
				# Free to go somewhere.
				var best: float = 0.0
				for side: Vector2i in TerrainData.SIDES:
					motor.position = ended
					var input: MoveInput = MoveInput.new()
					input.direction = Vector2(side)
					for step: int in 20:
						world.set_anchors([motor.position])
						motor.step(input, 0.0, 1.0 / 60.0)
						await get_tree().physics_frame
					best = maxf(best, Vector2(motor.position.x - ended.x, motor.position.z - ended.z).length())
				check(best > 0.8, title + ": can't leave, only %.2f m" % best)
				world.set_anchors([_center(0)])
				check(await _is_solid_at(spot), title + ": solid once they've left")
	check(tried.size() >= 6, "tried %s" % tried)


## Everyone starts on the dock and walks inland. Past the clearing, you walk around the palms.
func test_the_dock_and_the_way_inland_are_clear() -> void:
	for world_seed: int in range(1, 101):
		var data: TerrainData = TerrainData.new(IslandGenerator.new(world_seed))
		var dock: Transform3D = data.generator.dock_transform()
		var chunks: Dictionary[Vector2i, bool] = {}
		for x: int in range(-8, 9, 4):
			for z: int in range(-28, 17, 4):
				var at: Vector3 = dock * Vector3(x, 0, z)
				chunks[TerrainData.chunk_at(floori(at.x), floori(at.z))] = true
		for chunk: Vector2i in chunks:
			for spot: PropSpot in PropGround.props(data, chunk):
				var local: Vector3 = dock.affine_inverse() * spot.transform.origin
				check(absf(local.x) > 2.5 or local.z > 8.0 or local.z < -20.0,
						"seed %d: %s in the way at %s" % [world_seed, spot.kind, local])
