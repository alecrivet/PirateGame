class_name ShipControl
extends RefCounted
## The host's rules for one ship: who holds the wheel, who may work the sail and anchor,
## and what happens when everyone has left.

const SAIL_SETTINGS: Array[float] = [0.0, 0.5, 1.0]
const SAIL_PER_SECOND: float = 0.4

var _state: ShipState
var _layout: ShipLayout
var _reach: float = Tuning.number("ship.wheel_reach")
var _empty_limit: float = Tuning.number("ship.empty_ship_stops_after")
var _aboard: Dictionary[int, Vector3] = {}
var _sail_setting: int = 0
var _empty_for: float = 0.0


func _init(state: ShipState, layout: ShipLayout) -> void:
	_state = state
	_layout = layout


## aboard holds each player on the ship and where on deck they are.
func tick(delta: float, aboard: Dictionary[int, Vector3]) -> void:
	_aboard = aboard
	if _state.wheel_holder != 0 and not _near(_state.wheel_holder, &"wheel"):
		_free_wheel()
	_state.sail = move_toward(_state.sail, SAIL_SETTINGS[_sail_setting], SAIL_PER_SECOND * delta)
	if not aboard.is_empty():
		_empty_for = 0.0
		return
	_empty_for += delta
	if _empty_for >= _empty_limit:
		_sail_setting = 0
		_state.anchored = true


## A player uses the wheel, sail or anchor. Returns whether it worked.
func use(player: int, point: StringName) -> bool:
	if not _near(player, point):
		return false
	match point:
		&"wheel":
			if _state.wheel_holder == player:
				_free_wheel()
			elif _state.wheel_holder == 0:
				_state.wheel_holder = player
			else:
				return false
		&"sail":
			_sail_setting = (_sail_setting + 1) % SAIL_SETTINGS.size()
		&"anchor":
			_state.anchored = not _state.anchored
		_:
			return false
	return true


func steer(player: int, amount: float) -> void:
	if player == _state.wheel_holder:
		_state.steer = clampf(amount, -1.0, 1.0) if is_finite(amount) else 0.0


## Brings an empty ship back to a berth. Returns whether it worked.
func recall(position: Vector2, heading: float) -> bool:
	if not _aboard.is_empty():
		return false
	_free_wheel()
	_sail_setting = 0
	_state.sail = 0.0
	_state.speed = 0.0
	_state.anchored = true
	_state.aground = false
	_state.position = position
	_state.heading = heading
	return true


func _near(player: int, point: StringName) -> bool:
	return _aboard.has(player) and _layout.points.has(point) \
			and _aboard[player].distance_to(_layout.points[point]) <= _reach


func _free_wheel() -> void:
	_state.wheel_holder = 0
	_state.steer = 0.0
