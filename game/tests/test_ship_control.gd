extends TestCase
## The host's rules for who may do what on a ship.

const AT_WHEEL: StringName = &"wheel"
const STEP: float = 0.1

var control: ShipControl
var state: ShipState
var layout: ShipLayout = ShipLayout.load_file("res://ships/sloop_layout.json")
var aboard: Dictionary[int, Vector3] = {}


func before_each() -> void:
	state = ShipState.new()
	control = ShipControl.new(state, layout)
	aboard = {}


func _stand(player: int, point: StringName, away: Vector3 = Vector3.ZERO) -> void:
	aboard[player] = layout.points[point] + away
	control.tick(0.0, aboard)


func _pass(seconds: float) -> void:
	for i: int in roundi(seconds / STEP):
		control.tick(STEP, aboard)


func test_only_one_player_gets_the_wheel() -> void:
	_stand(2, AT_WHEEL)
	_stand(3, AT_WHEEL)
	check(control.use(2, AT_WHEEL), "first gets it")
	check(not control.use(3, AT_WHEEL), "second doesn't")
	equal(state.wheel_holder, 2, "holder")


func test_using_the_wheel_again_lets_go() -> void:
	_stand(2, AT_WHEEL)
	control.use(2, AT_WHEEL)
	control.use(2, AT_WHEEL)
	equal(state.wheel_holder, 0, "free")


func test_only_the_holder_steers() -> void:
	_stand(2, AT_WHEEL)
	_stand(3, AT_WHEEL)
	control.use(2, AT_WHEEL)
	control.steer(3, -1.0)
	equal(state.steer, 0.0, "ignored")
	control.steer(2, 0.5)
	equal(state.steer, 0.5, "obeyed")
	control.steer(2, 99.0)
	equal(state.steer, 1.0, "limited")
	control.steer(2, NAN)
	equal(state.steer, 0.0, "nonsense means straight ahead")


func test_wheel_is_freed_when_the_holder_is_gone() -> void:
	_stand(2, AT_WHEEL)
	control.use(2, AT_WHEEL)
	control.steer(2, 1.0)
	aboard.erase(2)
	control.tick(STEP, aboard)
	equal(state.wheel_holder, 0, "free")
	equal(state.steer, 0.0, "rudder will center")


func test_wheel_is_freed_when_the_holder_walks_off() -> void:
	_stand(2, AT_WHEEL)
	control.use(2, AT_WHEEL)
	_stand(2, AT_WHEEL, Vector3(0, 0, -1.9))
	equal(state.wheel_holder, 2, "still in reach")
	_stand(2, AT_WHEEL, Vector3(0, 0, -2.1))
	equal(state.wheel_holder, 0, "too far")


func test_sail_and_anchor_need_someone_there() -> void:
	check(not control.use(9, &"sail"), "not aboard")
	_stand(2, AT_WHEEL)
	check(not control.use(2, &"sail"), "too far from the sail")
	_stand(2, &"anchor")
	check(control.use(2, &"anchor"), "anchor in reach")
	check(state.anchored, "dropped")
	control.use(2, &"anchor")
	check(not state.anchored, "lifted")
	check(not control.use(2, &"cannon"), "unknown things do nothing")


func test_sail_goes_half_full_furled() -> void:
	_stand(2, &"sail")
	for expected: float in [0.5, 1.0, 0.0]:
		check(control.use(2, &"sail"), "works")
		_pass(4.0)
		near(state.sail, expected, 0.001, "sail")


func test_sail_moves_gradually() -> void:
	_stand(2, &"sail")
	control.use(2, &"sail")
	_pass(0.5)
	check(state.sail > 0.05 and state.sail < 0.45, "part way at %f" % state.sail)


func test_empty_ship_stops_after_30_seconds() -> void:
	_stand(2, &"sail")
	control.use(2, &"sail")
	_pass(5.0)
	aboard.clear()
	_pass(29.0)
	near(state.sail, 0.5, 0.001, "still sailing at 29 s")
	_pass(4.0)
	near(state.sail, 0.0, 0.001, "furled")
	check(state.anchored, "anchored")


func test_coming_back_in_time_keeps_it_sailing() -> void:
	_stand(2, &"sail")
	control.use(2, &"sail")
	_pass(5.0)
	aboard.clear()
	_pass(29.0)
	_stand(2, &"sail")
	_pass(3.0)
	aboard.clear()
	_pass(29.0)
	near(state.sail, 0.5, 0.001, "the wait started over")


func test_recall_only_when_empty() -> void:
	state.position = Vector2(500, 500)
	_stand(2, AT_WHEEL)
	check(not control.recall(Vector2(10, 20), 1.0), "someone is aboard")
	aboard.clear()
	control.tick(STEP, aboard)
	state.speed = 9.0
	state.aground = true
	check(control.recall(Vector2(10, 20), 1.0), "empty")
	equal(state.position, Vector2(10, 20), "at the dock")
	check(state.speed == 0.0 and state.sail == 0.0 and state.anchored and not state.aground, "at rest")
