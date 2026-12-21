extends TestCase
## The rules of flying pellets, and mistakes in guns.json.

const STEP := Pellet.STEP


func _gun(changes: Dictionary = {}) -> GunKind:
	var kind: GunKind = GunKind.new()
	var settings: Dictionary = {"pellets": 1, "size": 0.1, "spread": 0.0, "speed": 20.0, "drop": 0.0, "range": 10.0,
			"fuse": 0.0, "bounce": 0.0, "blast": 0.0, "push": 1.0, "kick": 1.0, "reload": 1.0}
	settings.merge(changes, true)
	for key: String in settings:
		kind.set(key, settings[key])
	return kind


func _nothing(_from: Vector3, _to: Vector3) -> Impact:
	return null


func _floor(from: Vector3, to: Vector3) -> Impact:
	return Impact.new(Vector3(to.x, 0, to.z), Vector3.UP) if from.y >= 0.0 and to.y < 0.0 else null


func _fly(pellet: Pellet, trace: Callable, seconds: float) -> void:
	for i: int in roundi(seconds / STEP):
		pellet.step(STEP, trace)


func test_every_gun_is_an_item_that_fits_the_rules() -> void:
	equal(GunCatalog.check_text(FileAccess.get_file_as_string(GunCatalog.PATH)), "", "guns.json")
	check(GunCatalog.kind(&"blunderbuss") != null, "the blunderbuss shoots")
	check(GunCatalog.kind(&"rum") == null, "rum doesn't")


func test_mistakes_are_named() -> void:
	var guns: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GunCatalog.PATH))
	var mistakes: Dictionary[String, Callable] = {
		"is not an item": func(g: Dictionary) -> void: g["bazooka"] = g["blunderbuss"],
		"has no \"kick\"": func(g: Dictionary) -> void: g["blunderbuss"].erase("kick"),
		"unknown setting": func(g: Dictionary) -> void: g["blunderbuss"]["kik"] = 1.0,
		"not negative": func(g: Dictionary) -> void: g["blunderbuss"]["push"] = -1.0,
		"more than 0": func(g: Dictionary) -> void: g["blunderbuss"]["speed"] = 0.0,
		"whole number": func(g: Dictionary) -> void: g["blunderbuss"]["pellets"] = 1.5,
		"never comes to rest": func(g: Dictionary) -> void: g["grenade_launcher"]["bounce"] = 1.0,
		"needs a \"fuse\"": func(g: Dictionary) -> void: g["grenade_launcher"]["fuse"] = 0.0,
		"needs a \"sound\"": func(g: Dictionary) -> void: g["blunderbuss"]["sound"] = "meow",
	}
	for expected: String in mistakes:
		var broken: Dictionary = guns.duplicate(true)
		mistakes[expected].call(broken)
		var issue: String = GunCatalog.check_text(JSON.stringify(broken))
		check(issue.contains(expected), "expected \"%s\", got \"%s\"" % [expected, issue])


func test_pellets_stop_at_their_range() -> void:
	var pellet: Pellet = Pellet.new(_gun(), Vector3.ZERO, Vector3(20, 0, 0))
	_fly(pellet, _nothing, 2.0)
	equal(pellet.end, Pellet.End.STOPPED, "spent")
	near(pellet.position.x, 10.0, 0.4, "how far")


func test_pellets_stop_at_a_wall() -> void:
	var wall: Callable = func(from: Vector3, to: Vector3) -> Impact:
		return Impact.new(Vector3(3, from.y, from.z), Vector3.LEFT) if from.x < 3.0 and to.x >= 3.0 else null
	var pellet: Pellet = Pellet.new(_gun(), Vector3.ZERO, Vector3(20, 0, 0))
	_fly(pellet, wall, 1.0)
	near(pellet.position.x, 3.0, 0.001, "at the wall")


func test_grenades_bounce_lower_each_time_then_burst() -> void:
	var gun: GunKind = _gun({"drop": 16.0, "range": 200.0, "fuse": 3.0, "bounce": 0.5, "blast": 5.0})
	var pellet: Pellet = Pellet.new(gun, Vector3(0, 4, 0), Vector3(5, 0, 0))
	var highest: float = 0.0
	var landed: bool = false
	while pellet.end == Pellet.End.FLYING:
		pellet.step(STEP, _floor)
		landed = landed or pellet.velocity.y > 0.0
		highest = maxf(highest, pellet.position.y) if landed else 0.0
	equal(pellet.end, Pellet.End.BURST, "bursts")
	near(pellet.age, 3.0, 0.02, "when the fuse runs out")
	check(highest > 0.5 and highest < 2.0, "bounced to %s of 4 m" % highest)
	check(pellet.position.y >= 0.0, "stays above the ground")


func test_a_grenade_at_rest_rides_a_moving_deck() -> void:
	var gun: GunKind = _gun({"drop": 16.0, "range": 200.0, "fuse": 3.0, "bounce": 0.5, "blast": 5.0})
	var deck: Callable = func(from: Vector3, to: Vector3) -> Impact:
		return Impact.new(Vector3(to.x, 0, to.z), Vector3.UP, Vector3(8, 0, 0)) if from.y >= 0.0 and to.y < 0.0 else null
	var pellet: Pellet = Pellet.new(gun, Vector3(0, 1, 0), Vector3.ZERO)
	_fly(pellet, deck, 2.8)
	near(pellet.velocity.x, 8.0, 0.5, "carried along")


func test_shots_scatter_the_same_way_everywhere() -> void:
	var gun: GunKind = _gun({"pellets": 200, "spread": 9.0})
	for aim: Vector3 in [Vector3.FORWARD, Vector3.UP, Vector3(1, 1, 0).normalized()]:
		var shot: Array[Vector3] = Pellet.scatter(gun, aim, 5)
		equal(shot, Pellet.scatter(gun, aim, 5), "same seed")
		check(shot != Pellet.scatter(gun, aim, 6), "another seed")
		var widest: float = 0.0
		for way: Vector3 in shot:
			widest = maxf(widest, rad_to_deg(way.angle_to(aim)))
		check(widest > 7.0 and widest < 9.01, "widest %s degrees" % widest)
