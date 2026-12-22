extends TestCase
## Emotes as data, and picking out what someone points at.

const GOOD := {"name": "Nod", "sound": "", "stays": false, "seconds": 1.0, "moves": [
		{"at": 0.0, "head": [0.0, 0.0, 0.0]}, {"at": 0.5, "head": [40.0, 0.0, 0.0]}]}


func test_shipped_emotes_are_valid() -> void:
	equal(EmoteCatalog.check_text(FileAccess.get_file_as_string(EmoteCatalog.PATH)), "", "emotes.json")
	var stay: Array = EmoteCatalog.kinds().values().filter(func(k: EmoteKind) -> bool: return k.stays)
	check(not stay.is_empty() and stay.size() < EmoteCatalog.kinds().size(), "some stay and some are over in a moment")


func test_mistakes_name_the_emote() -> void:
	var still: Array = [{"at": 0.0, "whole": [0.0, 0.0, 0.0]}]
	var wrong: Dictionary[String, Dictionary] = {
		" must have a name": {"name": ""},
		": there is no sound called \"meow\"": {"sound": "meow"},
		": \"stays\" must be true or false": {"stays": 1.0},
		": \"seconds\" must be more than 0, and at most 20": {"seconds": 0.0},
		" has no moves": {"moves": []},
		" has an unknown setting called \"loop\"": {"loop": true},
		": pirates have no part called \"tail\"": {"moves": [{"at": 0.0, "tail": [0.0, 0.0, 0.0]}]},
		": \"head\" must be three angles": {"moves": [{"at": 0.0, "head": [0.0, 0.0]}]},
		": every move must name the same parts": {"moves": [{"at": 0.0, "head": [0.0, 0.0, 0.0]}, {"at": 0.5, "body": [0.0, 0.0, 0.0]}]},
		": moves must start at 0, in order, and be over within its \"seconds\"": {"moves": [{"at": 0.2, "head": [0.0, 0.0, 0.0]}]},
		": only an emote that stays can move \"whole\", as people walk during the others": {"moves": still},
		": it repeats, so its last move must be at its \"seconds\" and the same as its first": {"stays": true},
	}
	equal(EmoteCatalog.check_text(JSON.stringify({"nod": GOOD})), "", "a good one")
	for message: String in wrong:
		var bad: Dictionary = GOOD.duplicate(true)
		bad.merge(wrong[message], true)
		equal(EmoteCatalog.check_text(JSON.stringify({"nod": bad})), "emotes.json: \"nod\"" + message, "message")


func test_moves_blend_and_repeat() -> void:
	var nod: EmoteKind = EmoteCatalog._read(&"nod", GOOD)
	near(nod.pose_at(0.25)[&"head"].x, 20.0, 0.01, "halfway to the first pose")
	near(nod.pose_at(0.9)[&"head"].x, 40.0, 0.01, "holds the last one")
	for kind: EmoteKind in EmoteCatalog.kinds().values():
		if kind.stays:
			for part: StringName in kind.poses[0]:
				var jump: Vector3 = kind.pose_at(kind.seconds * 3.0 - 0.001)[part] - kind.pose_at(kind.seconds * 3.0)[part]
				for axis: int in 3:
					near(wrapf(jump[axis], -180.0, 180.0), 0.0, 1.5, "%s: %s when it starts over" % [kind.id, part])


## The pirate goes back to normal afterward, even after a spin.
func test_the_pirate_takes_the_pose_and_lets_go() -> void:
	var pirate: PirateVisual = PirateVisual.new()
	add_child(pirate)
	for kind: EmoteKind in EmoteCatalog.kinds().values():
		var lowest: float = INF
		for i: int in 200:
			pirate.pose = kind.pose_at(i / 60.0)
			pirate.show_state(PlayerMotor.Mode.LAND, 0.0, true, 1.0 / 60.0)
			lowest = minf(lowest, pirate._whole.position.y if i > 60 else INF)
		if kind.poses[0].has(&"lift"):
			near(lowest, kind.poses[0][&"lift"].y, 0.05, "%s: how low" % kind.id)
		pirate.pose = {}
		for i: int in 120:
			pirate.show_state(PlayerMotor.Mode.LAND, 0.0, true, 1.0 / 60.0)
		for part: Node3D in [pirate._whole, pirate._head, pirate._arm_left, pirate._arm_right, pirate._leg_left, pirate._leg_right]:
			check(part.quaternion.get_angle() < 0.02, "%s: %s is back at %s" % [kind.id, part.name, part.rotation])
		near(pirate._whole.position.length(), 0.0, 0.01, "%s: back on the ground" % kind.id)
	pirate.free()


func _choose(sights: Array[Sight], way: Vector3, farthest: float = INF) -> String:
	var best: Sight = Sight.choose(sights, Vector3.ZERO, way.normalized(), 0.026, farthest)
	return best.title if best != null else ""


func test_the_right_thing_is_meant() -> void:
	var sights: Array[Sight] = [Sight.new("Sloop", Vector3(0, 0, -30), 5.0), Sight.new("Rum", Vector3(0, 0, -29), 0.4),
			Sight.new("Far", Vector3(200, 0, -400), 0.0), Sight.new("Behind", Vector3(0, 0, 10), 2.0)]
	equal(_choose(sights, Vector3.FORWARD), "Rum", "what lies on the ship, before the ship")
	equal(_choose(sights, Vector3(3, 0, -30)), "Sloop", "the ship itself")
	equal(_choose(sights, Vector3(206, 0, -400)), "Far", "a near miss far away")
	equal(_choose(sights, Vector3(0, 1, -1)), "", "nothing up there")
	equal(_choose(sights, Vector3.FORWARD, 10.0), "", "nothing behind a wall")


func test_markers_out_of_view_wait_at_the_edge() -> void:
	var view: Vector2 = Vector2(1280, 720)
	equal(MarkerView.spot(Vector3(0, 0, -50), view, 1.3), Vector3(640, 360, 1), "straight ahead")
	for side: Array in [[Vector3(50, 0, 1), 1], [Vector3(-50, 0, 1), -1], [Vector3(20, 0, 50), 1], [Vector3(-90, 0, -5), -1]]:
		var found: Vector3 = MarkerView.spot(side[0], view, 1.3)
		equal([signf(found.x - 640.0), found.z], [float(side[1]), 0.0], "turn this way for %s" % side[0])
	for i: int in 200:
		var found: Vector3 = MarkerView.spot(Vector3(sin(i), cos(i * 1.7), sin(i * 2.3)) * 30.0, view, 1.3)
		check(Rect2(Vector2(50, 50), view - Vector2(100, 100)).has_point(Vector2(found.x, found.y)), "on screen: %s" % found)


## Everything a world is made of says its own name, on any seed, without being loaded.
func test_islands_and_icebergs_say_their_names() -> void:
	for world_seed: int in [1, 5]:
		var world: World = World.new(world_seed)
		var home: Vector3 = world.dock_spawn().origin + Vector3.UP * 12.0
		var seen: int = 0
		for island: Island in world.terrain.generator.map.near(Vector2(home.x, home.z), 900.0):
			var top: Vector3 = Vector3(island.center.x, 0.0, island.center.y)
			top.y = world.terrain.height(floori(top.x), floori(top.z))
			if top.y < 1.0 or island == world.terrain.generator.map.home:
				continue
			# From just off its beach on this side, so nothing else is in between.
			var from: Vector3 = top + Vector3(home.x - top.x, 0.0, home.z - top.z).normalized() * (island.radius + 40.0)
			from.y = 6.0
			var best: Sight = Sight.choose(world.sights(from, from.direction_to(top)), from, from.direction_to(top), 0.03, INF)
			equal(best.title if best != null else "", island.title, "seed %d" % world_seed)
			seen += 1
		check(seen > 0, "seed %d has islands to look at" % world_seed)
		var bergs: int = 0
		for x: int in range(-1500, 1500, 60):
			for prop: SeaProp in world.props.near(Vector2(x, 400), 30.0):
				var top: float = prop.top_at(prop.position)
				if top < 2.0 or world.name_at(Vector3(prop.position.x, 0, prop.position.y)) == "":
					continue
				var at: Vector3 = Vector3(prop.position.x, top / 2.0, prop.position.y)
				var from: Vector3 = at + Vector3.UP * (top + 30.0)
				var best: Sight = Sight.choose(world.sights(from, Vector3.DOWN), from, Vector3.DOWN, 0.03, INF)
				equal(best.title if best != null else "", prop.title, "iceberg at %s" % prop.position)
				bergs += 1
		check(bergs > 0, "seed %d has icebergs to look at" % world_seed)
		world.free()
