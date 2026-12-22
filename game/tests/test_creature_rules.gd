extends TestCase

const Mode = PlayerMotor.Mode
const HOPPER: String = """{"hopper": {"model": "barrel", "size": 2.0, "draft": 0.8, "notice": 18.0, "wind_up": 1.0,
	"leap_height": 3.8, "leap_length": 40.0, "leap_time": 1.5, "rest": 5.0, "shove": 10.0, "leaves": {"goo": 0.5}, "splash": "splash"}}"""
const STEP: float = 1.0 / 60.0
## Whoever stands here is on the sloop's deck, in the open.
const DECK_SPOTS: Array[Vector3] = [
	Vector3(0.0, 1.5, 3.9), Vector3(1.25, 1.5, -4.0), Vector3(-1.5, 1.5, 1.0), Vector3(0.0, 1.5, 6.0),
]


func _hopper(at: Vector2) -> Creature:
	var spot: SeaSpot = SeaSpot.new()
	spot.rule = SeaRule.new()
	spot.rule.biome = &"somewhere"
	spot.rule.kind = &"hopper"
	spot.position = at
	return Creature.new(spot, CreatureCatalog.parse(HOPPER)[&"hopper"])


func _swimmer(id: int, at: Vector2, mode: Mode = Mode.SWIM) -> Prey:
	var state: PlayerState = PlayerState.new()
	state.id = id
	state.mode = mode
	state.position = Vector3(at.x, 0.0, at.y)
	return Prey.new(state, Course.of_player(state))


func _anywhere(_point: Vector2) -> bool:
	return true


func _landing(hopper: Creature, people: Array[Prey], time: float = 100.0, can_land: Callable = _anywhere) -> Vector2:
	return CreatureRules.landing(hopper, people, [], time, can_land)


func test_leaps_at_a_swimmer_in_reach() -> void:
	var hopper: Creature = _hopper(Vector2(50.0, 0.0))
	equal(_landing(hopper, [_swimmer(1, Vector2(50.0, 17.0))]), Vector2(50.0, 17.0), "lands on them")
	equal(_landing(hopper, [_swimmer(1, Vector2(50.0, 19.0))]), Vector2.INF, "too far away")
	equal(_landing(hopper, []), Vector2.INF, "nobody there")


func test_aims_ahead_of_a_swimmer() -> void:
	var prey: Prey = _swimmer(1, Vector2(10.0, 0.0))
	prey.course.speed = 2.0
	# Heading 0 is toward -Z, and it takes 2.5 s to get there.
	equal(_landing(_hopper(Vector2.ZERO), [prey]), Vector2(10.0, -5.0), "where they will be")


func test_leaps_only_so_far() -> void:
	var hopper: Creature = _hopper(Vector2.ZERO)
	hopper.kind.leap_length = 10.0
	equal(_landing(hopper, [_swimmer(1, Vector2(9.0, 0.0))]), Vector2(9.0, 0.0), "near enough")
	equal(_landing(hopper, [_swimmer(1, Vector2(11.0, 0.0))]), Vector2.INF, "seen, but out of reach")


func test_ignores_people_ashore() -> void:
	var hopper: Creature = _hopper(Vector2.ZERO)
	var ashore: Prey = _swimmer(1, Vector2(5.0, 0.0), Mode.LAND)
	equal(_landing(hopper, [ashore]), Vector2.INF, "alone")
	equal(_landing(hopper, [ashore, _swimmer(2, Vector2(0.0, 12.0))]), Vector2(0.0, 12.0), "goes for the swimmer")


func test_picks_the_nearest_it_can_land_past() -> void:
	var hopper: Creature = _hopper(Vector2.ZERO)
	var people: Array[Prey] = [_swimmer(1, Vector2(12.0, 0.0)), _swimmer(2, Vector2(-8.0, 0.0))]
	equal(_landing(hopper, people), Vector2(-8.0, 0.0), "the nearest")
	var east: Callable = func(point: Vector2) -> bool: return point.x > 0.0
	equal(_landing(hopper, people, 100.0, east), Vector2(12.0, 0.0), "land is in the way of the nearest")


## Sails a sloop past a hopper and follows the leap, with the ship's real rules.
func _leap_at_ship(from: Vector2, spot: Vector3, steer: float, can_land: Callable) -> Dictionary:
	var hopper: Creature = _hopper(from)
	var layout: ShipLayout = ShipLayout.load_file("res://ships/sloop_layout.json")
	var model: SailModel = SailModel.new(layout)
	var ship: ShipState = ShipState.new()
	ship.sail = 1.0
	ship.speed = 5.5
	ship.steer = steer
	ship.rudder = steer
	var on_deck: PlayerState = PlayerState.new()
	on_deck.id = 1
	on_deck.mode = Mode.ABOARD
	on_deck.ship_id = 1
	on_deck.position = spot
	var time: float = 100.0
	var course: Course = Course.of_ship(ship, model.turn_rate(ship), layout)
	var to: Vector2 = CreatureRules.landing(hopper, [Prey.new(on_deck, course)], [course], time, can_land)
	var seen: Dictionary = {"to": to, "hit": false, "clear": false, "across": false}
	if not to.is_finite():
		return seen
	hopper.leap(from, to, time + hopper.kind.wind_up)
	while hopper.flown(time) < 1.0:
		model.step(ship, STEP, func(_point: Vector2) -> bool: return false, 0.55)
		time += STEP
		var feet: Vector3 = ShipFloat.pose(ship, time) * spot
		seen["hit"] = seen["hit"] or CreatureRules.touches(hopper, time - STEP, time, feet)
	var beside: Vector2 = (to - ship.position).rotated(-ship.heading)
	var moved: Vector3 = layout.push_outside(Vector3(beside.x, 0.0, beside.y), hopper.kind.size / 2.0)
	seen["clear"] = moved == Vector3(beside.x, 0.0, beside.y)
	var there: Vector2 = Vector2(spot.x, spot.z).rotated(ship.heading) + ship.position
	seen["across"] = (to - there).dot(to - from) > 0.0
	return seen


func test_crosses_the_deck_of_a_moving_ship_and_lands_beyond() -> void:
	var leaps: int = 0
	for steer: float in [-1.0, 0.0, 1.0]:
		for spot: Vector3 in DECK_SPOTS:
			for i: int in 16:
				var from: Vector2 = Vector2.from_angle(TAU * i / 16.0) * 15.0
				var seen: Dictionary = _leap_at_ship(from, spot, steer, _anywhere)
				var title: String = "from %s at %s, steering %s" % [from, spot, steer]
				if from.distance_to(Vector2(spot.x, spot.z)) > 18.0:
					equal(seen["to"], Vector2.INF, title + ": leapt at someone out of reach")
					continue
				leaps += 1
				check(seen["hit"], title + ": missed someone standing still")
				check(seen["clear"], title + ": came down on the ship")
				check(seen["across"], title + ": didn't cross the deck")
	check(leaps > 100, "only %d were in reach" % leaps)


func test_lands_in_water() -> void:
	var from: Vector2 = Vector2(-12.0, 0.0)
	var spot: Vector3 = DECK_SPOTS[2]
	var free: Vector2 = _leap_at_ship(from, spot, 0.0, _anywhere)["to"]
	var island: Callable = func(point: Vector2) -> bool: return point.distance_to(free) > 1.5
	var other: Vector2 = _leap_at_ship(from, spot, 0.0, island)["to"]
	check(other.is_finite() and other.distance_to(free) > 1.5, "comes down beside the island, got %s" % other)
	var nowhere: Callable = func(_point: Vector2) -> bool: return false
	equal(_leap_at_ship(from, spot, 0.0, nowhere)["to"], Vector2.INF, "stays, with no water to land in")


func test_waits_under_a_ship() -> void:
	equal(_leap_at_ship(Vector2(0.0, -5.0), DECK_SPOTS[0], 0.0, _anywhere)["to"], Vector2.INF, "the hull is above it")


func test_rests_between_leaps() -> void:
	var hopper: Creature = _hopper(Vector2.ZERO)
	var people: Array[Prey] = [_swimmer(1, Vector2(10.0, 0.0))]
	hopper.leap(Vector2(0.0, 0.0), Vector2(5.0, 0.0), 100.0)
	equal(_landing(hopper, people, 100.5), Vector2.INF, "in the air")
	equal(_landing(hopper, people, 106.4), Vector2.INF, "resting")
	equal(_landing(hopper, people, 106.6), Vector2(10.0, 0.0), "rested")


func test_the_arc() -> void:
	var hopper: Creature = _hopper(Vector2(3.0, 4.0))
	var start: Vector2 = Vector2(3.0, 4.0)
	var bob: float = WaveField.height(start, 7.0)
	equal(hopper.place(7.0), Vector3(3.0, bob, 4.0), "bobs where the seed put it")
	hopper.leap(start, Vector2(23.0, 4.0), 50.0)
	near(hopper.place(49.9).x, 3.0, 0.001, "still there while it winds up")
	near(hopper.place(50.75).x, 13.0, 0.001, "halfway")
	near(hopper.place(50.75).y, 3.8, 0.7, "as high as it goes, give or take the waves")
	equal(hopper.place(60.0), Vector3(23.0, WaveField.height(Vector2(23.0, 4.0), 60.0), 4.0), "rests where it landed")


func test_only_hits_whoever_is_in_the_way() -> void:
	var hopper: Creature = _hopper(Vector2.ZERO)
	hopper.leap(Vector2.ZERO, Vector2(20.0, 0.0), 50.0)
	var feet: Vector3 = Vector3(10.0, 1.5, 0.0)
	check(CreatureRules.touches(hopper, 50.5, 51.0, feet), "even after a slow moment, when it passed in between")
	check(not CreatureRules.touches(hopper, 50.0, 50.2, feet), "not there yet")
	check(not CreatureRules.touches(hopper, 50.5, 51.0, feet + Vector3(0.0, 0.0, 3.0)), "beside it")
	check(not CreatureRules.touches(hopper, 48.0, 49.0, Vector3.ZERO), "touching one that rests is harmless")
	check(not CreatureRules.touches(hopper, 58.0, 59.0, Vector3(20.0, 0.0, 0.0)), "also after it landed")


func test_the_push_goes_along_and_up() -> void:
	var hopper: Creature = _hopper(Vector2.ZERO)
	hopper.leap(Vector2.ZERO, Vector2(0.0, 20.0), 50.0)
	var push: Vector3 = CreatureRules.push(hopper)
	near(push.length(), 10.0, 0.001, "strength")
	check(push.z > 5.0 and push.y > 5.0 and absf(push.x) < 0.001, "direction %s" % push)
