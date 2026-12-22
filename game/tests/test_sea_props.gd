extends MotorTestCase
## Icebergs, and whatever else stands in the sea.

const SHARDS := 5
const SEEDS: int = 6
const DRAFT: float = 1.5
## The narrowest channel a sloop fits through.
const CHANNEL: float = 12.0
const REACH: float = 500.0
## Two seas that lie on top of each other everywhere, with things of every size in both.
const CROWDED: String = """{
	"one": {"name": "One", "patch_size": 200.0, "share": 1.0, "clear_of_dock": 0.0, "ship_pace": 1.0, "swim_pace": 1.0, "sight": 20.0, "light_depth": 10.0, "drift": ["sea_specks"],
		"colors": ["#000000", "#111111", "#222222", "#333333", "#444444"], "props": {
			"iceberg_peak": {"name": "Thing", "spacing": 112.0, "chance": 1.0, "depth": 10.0, "room": 28.0},
			"iceberg_floe": {"name": "Thing", "spacing": 48.0, "chance": 1.0, "depth": 4.0, "room": 12.0}},
		"creatures": {"crab": {"name": "Thing", "spacing": 10.0, "chance": 1.0, "depth": 1.0, "room": 1.0}}},
	"two": {"name": "Two", "patch_size": 200.0, "share": 1.0, "clear_of_dock": 0.0, "ship_pace": 1.0, "swim_pace": 1.0, "sight": 20.0, "light_depth": 10.0, "drift": ["sea_specks"],
		"colors": ["#000000", "#111111", "#222222", "#333333", "#444444"], "props": {
			"iceberg_horns": {"name": "Thing", "spacing": 100.0, "chance": 1.0, "depth": 10.0, "room": 25.0},
			"iceberg_table": {"name": "Thing", "spacing": 92.0, "chance": 1.0, "depth": 10.0, "room": 23.0},
			"iceberg_block": {"name": "Thing", "spacing": 68.0, "chance": 1.0, "depth": 7.0, "room": 17.0}}, "creatures": {}}
}"""

var streamer: SeaPropStreamer


func _open(_point: Vector2, _draft: float) -> bool:
	return false


func _crowded(world_seed: int) -> SeaBiomes:
	return SeaBiomes.new(world_seed, Vector2.ZERO, _open, SeaBiomeCatalog.parse(CROWDED))


func _all_spots(sea: SeaBiomes) -> Array[SeaSpot]:
	var found: Array[SeaSpot] = []
	for biome: SeaBiome in sea.biomes():
		for rule: SeaRule in biome.props:
			found.append_array(sea.spots_near(rule, Vector2(300.0, -200.0), REACH))
	return found


func _first(props: SeaProps, kind: StringName) -> SeaProp:
	for prop: SeaProp in props.near(Vector2(300.0, -200.0), REACH):
		if prop.kind == kind:
			return prop
	check(false, "there is no %s" % kind)
	return null


func _stream(props: SeaProps) -> void:
	streamer = SeaPropStreamer.new(props)
	add_child(streamer)
	_scenery.append(streamer)


# --- Where they are ---

func test_nothing_is_in_the_way_of_anything_else() -> void:
	for world_seed: int in SEEDS:
		var spots: Array[SeaSpot] = _all_spots(_crowded(world_seed))
		var kinds: Dictionary[StringName, int] = {}
		for spot: SeaSpot in spots:
			kinds[spot.rule.kind] = kinds.get(spot.rule.kind, 0) + 1
			for other: SeaSpot in spots:
				var apart: float = spot.position.distance_to(other.position)
				if other != spot and apart < spot.rule.room + other.rule.room - 0.01:
					check(false, "seed %d: %s and %s are %.1f m apart" % [world_seed, spot.key(), other.key(), apart])
		equal(kinds.size(), 5, "seed %d has some of every kind: %s" % [world_seed, kinds])


func test_the_biggest_stays_when_two_want_one_place() -> void:
	var sea: SeaBiomes = _crowded(1)
	for rule: SeaRule in sea.biomes()[0].props:
		if rule.kind == &"iceberg_peak":
			for x: int in range(-5, 5):
				check(sea.spot_in(rule, Vector2i(x, 3)) != null, "nothing pushes out the peak in square %d" % x)


func test_creatures_do_not_start_inside_props() -> void:
	var sea: SeaBiomes = _crowded(2)
	var crabs: Array[SeaSpot] = sea.spots_near(sea.biomes()[0].creatures[0], Vector2(300.0, -200.0), 150.0)
	check(crabs.size() > 50, "only %d crabs" % crabs.size())
	var props: Array[SeaSpot] = _all_spots(sea)
	for crab: SeaSpot in crabs:
		for spot: SeaSpot in props:
			if crab.position.distance_to(spot.position) < spot.rule.room:
				check(false, "%s is in the way of %s" % [crab.key(), spot.key()])


func test_the_order_of_asking_changes_nothing() -> void:
	var one: SeaProps = SeaProps.new(_crowded(5))
	var two: SeaProps = SeaProps.new(_crowded(5))
	var points: Array[Vector2] = []
	for x: int in range(-300, 300, 7):
		for z: int in range(-300, 300, 7):
			points.append(Vector2(x, z))
	var before: Array[bool] = []
	for point: Vector2 in points:
		before.append(one.is_blocked(point, DRAFT))
	check(before.has(true) and before.has(false), "some of it is blocked")
	points.reverse()
	before.reverse()
	for i: int in points.size():
		if two.is_blocked(points[i], DRAFT) != before[i]:
			check(false, "%s depends on the order" % points[i])
			return


# --- Mistakes in the data ---

func test_every_real_prop_is_complete() -> void:
	for biome: SeaBiome in SeaBiomeCatalog.biomes().values():
		for rule: SeaRule in biome.props:
			equal(SeaProps.problem(rule), "", rule.kind)


func test_mistakes_are_named() -> void:
	for change: Array in [
		["\"iceberg_peak\"", "\"iceberg_paek\"", "no model called \"iceberg_paek\""],
		["\"iceberg_peak\"", "\"palm_1\"", "\"palm_1\" has no solid shape"],
		["\"iceberg_peak\"", "\"sloop\"", "\"sloop\" must be a model with one part"],
		["\"room\": 28.0", "\"room\": 8.0", "\"room\" must be at least"],
		["\"spacing\": 112.0", "\"spacing\": 60.0", "\"spacing\" must be at least 112"],
	]:
		var biomes: Dictionary[StringName, SeaBiome] = SeaBiomeCatalog.parse(CROWDED.replace(change[0], change[1]))
		var issue: String = ""
		for rule: SeaRule in biomes[&"one"].props:
			issue += SeaProps.problem(rule)
		check(issue.contains(change[2]), "expected a message with '%s', got '%s'" % [change[2], issue])


# --- Solid ---

## The host's rule, which draws nothing, must agree with what players feel.
func test_ships_and_players_hit_the_same_ice() -> void:
	var props: SeaProps = SeaProps.new(_crowded(3))
	_stream(props)
	for kind: StringName in [&"iceberg_peak", &"iceberg_horns", &"iceberg_table", &"iceberg_floe"]:
		var prop: SeaProp = _first(props, kind)
		streamer.set_anchors([Vector3(prop.position.x, 0.0, prop.position.y)])
		await get_tree().physics_frame
		await get_tree().physics_frame
		var hits: int = 0
		for x: int in range(-25, 26):
			for z: int in range(-25, 26):
				var at: Vector2 = prop.position + Vector2(x + 0.13, z + 0.29)
				var from: Vector3 = Vector3(at.x, 60.0, at.y)
				var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 80.0)
				var hit: Dictionary = motor.get_world_3d().direct_space_state.intersect_ray(ray)
				for draft: float in [0.5, DRAFT, 2.5]:
					var felt: bool = hit.has("position") and (hit["position"] as Vector3).y > -draft + 0.01
					hits += int(felt)
					if props.is_blocked(at, draft) != felt:
						check(false, "%s at %d, %d with a draft of %.1f: a player feels %s" % [kind, x, z, draft, hit])
						return
		check(hits > 20, "%s is solid somewhere" % kind)


func test_solid_around_everyone_and_nowhere_else() -> void:
	var props: SeaProps = SeaProps.new(_crowded(4))
	_stream(props)
	var near_prop: SeaProp = props.near(Vector2(0.0, 0.0), 100.0)[0]
	var far_prop: SeaProp = props.near(Vector2(5000.0, 3000.0), 100.0)[0]
	var here: Vector3 = Vector3(near_prop.position.x, 5.0, near_prop.position.y)
	var there: Vector3 = Vector3(far_prop.position.x, 5.0, far_prop.position.y)
	check(not streamer.is_ready_at(here), "nothing is solid yet")
	streamer.set_anchors([here, there])
	check(streamer.is_ready_at(here) and streamer.is_ready_at(there), "both at once")
	streamer.set_anchors([there])
	check(not streamer.is_ready_at(here), "gone where nobody is")
	check(streamer.is_ready_at(there), "still here")


func test_a_player_who_arrives_on_ice_stands() -> void:
	var props: SeaProps = SeaProps.new(_crowded(3))
	_stream(props)
	for kind: StringName in [&"iceberg_peak", &"iceberg_table", &"iceberg_floe"]:
		var prop: SeaProp = _first(props, kind)
		var top: float = prop.top_at(prop.position)
		var at: Vector3 = Vector3(prop.position.x, top + 0.05, prop.position.y)
		motor.place(at)
		streamer.set_anchors([at])
		check(streamer.is_ready_at(at), "%s is ready" % kind)
		await run(1.0)
		near(motor.position.y, top, 0.05, "stands on %s" % kind)
		equal(motor.mode, PlayerMotor.Mode.LAND, "on land")


## The middle of the highest block, relative to the prop. The one nearest the stairs, if there are more.
func _summit(prop: SeaProp) -> Vector2:
	var best: Array = [-INF]
	for x: int in range(-30, 30):
		for z: int in range(-30, 30):
			var spot: Array = [prop.shape.top_at(Vector2(x + 0.5, z + 0.5)), x + 0.5, -absf(z + 0.5), z + 0.5]
			if spot > best:
				best = spot
	return Vector2(best[1], best[3])


## Swims up to the side with stairs, which is the model's +X, and keeps jumping toward the top.
func test_a_swimmer_can_climb_to_the_top() -> void:
	var props: SeaProps = SeaProps.new(_crowded(3))
	_stream(props)
	for kind: StringName in [&"iceberg_peak", &"iceberg_table", &"iceberg_block", &"iceberg_floe"]:
		var prop: SeaProp = _first(props, kind)
		var summit: Vector2 = _summit(prop)
		var goal: float = prop.shape.top_at(summit)
		var toward: Vector2 = Vector2.LEFT.rotated(-prop.turn)
		var start: Vector2 = prop.position + Vector2(prop.shape.radius + 2.0, summit.y).rotated(-prop.turn)
		streamer.set_anchors([Vector3(prop.position.x, 0.0, prop.position.y)])
		motor.place(Vector3(start.x, -1.3, start.y))
		motor.mode = PlayerMotor.Mode.SWIM
		var input: MoveInput = walk(toward)
		await run(40.0, input, 0.0, func() -> void:
			var there: bool = motor.position.y >= goal - 0.05
			input.direction = Vector2.ZERO if there else toward
			input.jump = not there)
		near(motor.position.y, goal, 0.1, "height reached on %s" % kind)


func test_a_swimmer_is_stopped_by_a_cliff() -> void:
	var props: SeaProps = SeaProps.new(_crowded(3))
	_stream(props)
	var prop: SeaProp = _first(props, &"iceberg_table")
	var toward: Vector2 = Vector2.RIGHT.rotated(-prop.turn)
	var start: Vector2 = prop.position - toward * (prop.shape.radius + 2.0)
	streamer.set_anchors([Vector3(prop.position.x, 0.0, prop.position.y)])
	motor.place(Vector3(start.x, -1.3, start.y))
	motor.mode = PlayerMotor.Mode.SWIM
	await run(12.0, walk(toward))
	var gone: float = Vector2(motor.position.x, motor.position.z).distance_to(start)
	check(gone > 1.5 and gone < 12.0, "went %.1f m" % gone)
	check(motor.position.y < 2.0, "didn't go up the cliff")


# --- Drawn ---

func test_draws_everything_within_500_m() -> void:
	var props: SeaProps = SeaProps.new(_crowded(3))
	_stream(props)
	var camera: Camera3D = Camera3D.new()
	camera.position = Vector3(300.0, 5.0, -200.0)
	add_child(camera)
	_scenery.append(camera)
	camera.make_current()
	await get_tree().process_frame
	await get_tree().process_frame
	check(await until(func() -> bool: return not streamer.is_in_group(&"loading"), 20.0), "finishes")
	# Without a window, Godot keeps how many copies there are but not where.
	var eye: Vector2 = Vector2(camera.position.x, camera.position.z)
	var missing: Array[SeaProp] = props.near(eye, REACH)
	check(missing.size() > 100, "only %d things to draw" % missing.size())
	for patch: Node3D in streamer.find_children("*", "Node3D", false, false):
		var area: Rect2 = Rect2(patch.position.x - 64.0, patch.position.z - 64.0, 128.0, 128.0)
		var inside: Array[SeaProp] = props.near(area.get_center(), 100.0).filter(func(prop: SeaProp) -> bool:
			return area.has_point(prop.position))
		var drawn: int = 0
		for shown: MultiMeshInstance3D in patch.get_children():
			drawn += shown.multimesh.instance_count
		equal(drawn, inside.size(), "copies in the patch at %s" % patch.position)
		if area.get_center().distance_to(eye) < SeaPropStreamer.FADES_FROM:
			missing = missing.filter(func(prop: SeaProp) -> bool: return not inside.has(prop))
	equal(missing.size(), 0, "things within 500 m that are missing or faded")


# --- The real sea ---

func _ice(world: World) -> Vector2:
	var dock: Vector3 = world.dock_transform().origin
	for i: int in 40000:
		var at: Vector2 = Vector2(dock.x, dock.z) + Vector2.from_angle(i * 2.4) * (150.0 + i * 0.05)
		if TerrainData.SIDES.all(func(side: Vector2i) -> bool: return world.sea.amount(&"ice", at + side * 70.0) == 1.0):
			return at
	check(false, "there is no thick ice")
	return Vector2.ZERO


## Floods outward from the west side of thick ice, keeping half a channel clear on every side.
func test_a_sloop_can_cross_the_ice() -> void:
	const WIDE: int = 300
	const STEP_ACROSS: int = 3
	for world_seed: int in range(1, SEEDS + 1):
		var world: World = World.new(world_seed)
		var middle: Vector2 = _ice(world)
		var clear: Callable = func(cell: Vector2i) -> bool:
			var at: Vector2 = middle + Vector2(cell) * STEP_ACROSS
			for i: int in 12:
				if world.props.is_blocked(at + Vector2.from_angle(TAU * i / 12.0) * CHANNEL / 2.0, DRAFT):
					return false
			return not world.props.is_blocked(at, DRAFT)
		var half: int = floori(WIDE / 2.0 / STEP_ACROSS)
		var queue: Array[Vector2i] = []
		var seen: Dictionary[Vector2i, bool] = {}
		for z: int in range(-half, half + 1):
			if clear.call(Vector2i(-half, z)):
				queue.append(Vector2i(-half, z))
				seen[Vector2i(-half, z)] = true
		var crossed: bool = false
		while not queue.is_empty():
			var cell: Vector2i = queue.pop_back()
			crossed = crossed or cell.x == half
			for side: Vector2i in TerrainData.SIDES:
				var next: Vector2i = cell + side
				if maxi(absi(next.x), absi(next.y)) <= half and not seen.has(next) and clear.call(next):
					seen[next] = true
					queue.append(next)
		check(crossed, "seed %d: no way across the ice at %s" % [world_seed, middle])
		check(world.props.near(middle, 100.0).size() >= 3, "seed %d: there is hardly any ice at %s" % [world_seed, middle])
		world.free()


func test_a_ship_runs_aground_on_ice_and_gets_free() -> void:
	var world: World = World.new(1)
	var layout: ShipLayout = ShipLayout.load_file("res://ships/sloop_layout.json")
	var model: SailModel = SailModel.new(layout)
	for prop: SeaProp in world.props.near(_ice(world), 100.0):
		var state: ShipState = ShipState.new()
		state.sail = 1.0
		state.position = prop.position + Vector2(0.0, prop.shape.radius + 10.0)
		for i: int in 60 * 20:
			model.step(state, STEP, world.is_blocked.bind(layout.draft))
		check(state.aground, "stopped by %s" % prop.kind)
		check(state.position.distance_to(prop.position) < prop.shape.radius + 10.0, "after moving")
		state.sail = 0.0
		for i: int in 60 * 30:
			model.step(state, STEP, world.is_blocked.bind(layout.draft))
		check(not state.aground, "drifts free of %s" % prop.kind)
	world.free()


func test_is_blocked_is_quick() -> void:
	var world: World = World.new(1)
	var middle: Vector2 = _ice(world)
	var points: PackedVector2Array = []
	for i: int in 50000:
		points.append(middle + Vector2.from_angle(i * 2.4) * (i % 100))
	for title: String in ["first time", "after that"]:
		var started: int = Time.get_ticks_usec()
		for point: Vector2 in points:
			world.is_blocked(point, DRAFT)
		var each: float = (Time.get_ticks_usec() - started) / float(points.size())
		print("is_blocked in thick ice, %s: %.2f microseconds" % [title, each])
		check(each < 30.0, "%s, it takes %.1f microseconds" % [title, each])
	world.free()
