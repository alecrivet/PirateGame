extends TestCase
## The automatic helmsman, sailing with the real ship rules.

const STEP: float = 1.0 / 60.0

var _model: SailModel
var _state: ShipState


func before_each() -> void:
	_model = SailModel.new(ShipLayout.load_file("res://ships/sloop_layout.json"))
	_state = ShipState.new()
	_state.sail = 1.0


func _open_sea(_point: Vector2) -> bool:
	return false


func _round_island(center: Vector2, radius: float) -> Callable:
	return func(point: Vector2) -> bool: return point.distance_to(center) < radius


## Sails until within 15 m. Returns the seconds taken, or -1 after running aground or taking too long.
func _sail_to(target: Vector2, is_blocked: Callable, limit: float = 200.0) -> float:
	var time: float = 0.0
	while time < limit:
		_state.steer = Helmsman.steer(_state, target, is_blocked)
		_model.step(_state, STEP, is_blocked)
		time += STEP
		if _state.aground:
			return -1.0
		if _state.position.distance_to(target) < 15.0:
			return time
	return -1.0


func test_turns_the_shorter_way() -> void:
	check(Helmsman.steer(_state, Vector2(100, -100), _open_sea) > 0.0, "right")
	check(Helmsman.steer(_state, Vector2(-100, -100), _open_sea) < 0.0, "left")
	near(Helmsman.steer(_state, Vector2(0, -100), _open_sea), 0.0, 0.001, "straight on")


func test_rudder_stays_within_reach() -> void:
	for angle: int in range(0, 360, 15):
		var rudder: float = Helmsman.steer(_state, Vector2.from_angle(deg_to_rad(angle)) * 200.0, _open_sea)
		check(absf(rudder) <= 1.0, "%d degrees gives %f" % [angle, rudder])


func test_reaches_a_target_ahead_without_wandering() -> void:
	var time: float = _sail_to(Vector2(0, -400), _open_sea)
	check(time > 0.0 and time < 50.0, "took %f s" % time)


func test_turns_around_for_a_target_behind() -> void:
	check(_sail_to(Vector2(0, 300), _open_sea) > 0.0, "arrived")


func test_sails_around_an_island_in_the_way() -> void:
	for side: float in [-30.0, 0.0, 30.0]:
		before_each()
		check(_sail_to(Vector2(0, -400), _round_island(Vector2(side, -200), 50.0)) > 0.0, "island at x = %f" % side)


func test_finds_the_gap_between_two_islands() -> void:
	var is_blocked: Callable = func(point: Vector2) -> bool:
		return absf(point.y + 200.0) < 20.0 and absf(point.x - 25.0) > 15.0 and absf(point.x) < 200.0
	check(_sail_to(Vector2(0, -400), is_blocked) > 0.0, "arrived")
