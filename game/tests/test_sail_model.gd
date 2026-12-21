extends TestCase

const STEP: float = 1.0 / 60.0

var _layout: ShipLayout = ShipLayout.load_file("res://ships/sloop_layout.json")


func _open_sea(_point: Vector2) -> bool:
	return false


func _model() -> SailModel:
	return SailModel.new(_layout)


func _run(state: ShipState, seconds: float, blocked: Callable = _open_sea) -> void:
	var model: SailModel = _model()
	for i: int in roundi(seconds / STEP):
		model.step(state, STEP, blocked)


func _sailing(speed: float = 10.0) -> ShipState:
	var state: ShipState = ShipState.new()
	state.sail = 1.0
	state.speed = speed
	return state


func test_reaches_full_speed() -> void:
	var state: ShipState = _sailing(0.0)
	_run(state, 20.0)
	check(state.speed >= 9.5 and state.speed <= 10.0, "speed %f" % state.speed)


func test_sails_the_way_it_points() -> void:
	var state: ShipState = _sailing()
	_run(state, 1.0)
	check(state.position.y < -9.0 and absf(state.position.x) < 0.01, "heading 0 goes to -Z: %s" % state.position)
	state = _sailing()
	state.heading = PI / 2.0
	_run(state, 1.0)
	check(state.position.x > 9.0 and absf(state.position.y) < 0.01, "a quarter turn right goes to +X: %s" % state.position)


func test_half_sail_is_slower() -> void:
	var state: ShipState = _sailing(0.0)
	state.sail = 0.5
	_run(state, 30.0)
	near(state.speed, 5.0, 0.3, "half sail")


func test_turns_at_speed_but_not_when_stopped() -> void:
	var state: ShipState = _sailing()
	state.steer = 1.0
	_run(state, 3.0)
	var before: float = state.heading
	_run(state, 1.0)
	var turned: float = rad_to_deg(state.heading - before)
	check(turned >= 15.0 and turned <= 20.0, "turned %f degrees right in a second" % turned)
	state = ShipState.new()
	state.steer = 1.0
	_run(state, 1.0)
	check(absf(rad_to_deg(state.heading)) < 1.0, "stopped ships barely turn")


func test_rudder_centers_when_let_go() -> void:
	var state: ShipState = _sailing()
	state.steer = 1.0
	_run(state, 2.0)
	near(state.rudder, 1.0, 0.001, "hard over")
	state.steer = 0.0
	_run(state, 2.0)
	near(state.rudder, 0.0, 0.001, "centered")


func test_anchor_stops_the_ship() -> void:
	var state: ShipState = _sailing()
	state.anchored = true
	_run(state, 5.0)
	equal(state.speed, 0.0, "speed")


func _any_blocked(state: ShipState, blocked: Callable) -> bool:
	return _model().touching(state.position, state.heading, blocked) > 0


func test_running_aground_stops_outside_the_land() -> void:
	var land: Callable = func(point: Vector2) -> bool: return point.y < -50.0
	var state: ShipState = _sailing()
	_run(state, 15.0, land)
	check(state.aground, "aground")
	equal(state.speed, 0.0, "speed")
	check(not _any_blocked(state, land), "hull is still in the water")
	check(state.position.y < -40.0, "got close: %s" % state.position)


func test_backs_off_once_the_sail_is_up() -> void:
	var land: Callable = func(point: Vector2) -> bool: return point.y < -50.0
	var state: ShipState = _sailing()
	_run(state, 15.0, land)
	var stuck_at: float = state.position.y
	state.sail = 0.0
	_run(state, 1.0, land)
	near(state.position.y - stuck_at, 1.0, 0.1, "backs away at 1 m/s")
	_run(state, 9.0, land)
	check(not state.aground, "free again")
	check(state.position.y - stuck_at >= 5.9, "with room to turn: %f" % (state.position.y - stuck_at))


func test_stern_blocked_too_still_gets_free() -> void:
	# A gap barely longer than the ship: land ahead and astern, open to the right.
	var land: Callable = func(point: Vector2) -> bool: return (point.y < -8.0 or point.y > 8.0) and point.x < 6.0
	var state: ShipState = _sailing(2.0)
	_run(state, 10.0, land)
	state.sail = 0.0
	_run(state, 60.0, land)
	state.sail = 1.0
	_run(state, 120.0, land)
	check(state.position.length() > 30.0, "escaped to %s" % state.position)


func test_tilt_is_limited_and_height_follows_waves() -> void:
	var steepest: float = 0.0
	for i: int in 2000:
		var state: ShipState = ShipState.new()
		state.position = Vector2(i * 3.1, i * 1.3)
		state.heading = i * 0.1
		var pose: Transform3D = ShipFloat.pose(state, i * 0.37)
		steepest = maxf(steepest, rad_to_deg(pose.basis.y.angle_to(Vector3.UP)))
		check(absf(pose.origin.y) <= 0.6, "height in wave range")
		near(pose.basis.determinant(), 1.0, 0.001, "no stretching")
	check(steepest <= 8.01, "steepest tilt %f" % steepest)
	check(steepest > 1.0, "it does rock: %f" % steepest)


func test_pose_points_along_heading() -> void:
	var state: ShipState = ShipState.new()
	state.heading = PI / 2.0
	var forward: Vector3 = -ShipFloat.pose(state, 1.0).basis.z
	check(forward.dot(Vector3.RIGHT) > 0.98, "heading a quarter turn right faces +X: %s" % forward)
