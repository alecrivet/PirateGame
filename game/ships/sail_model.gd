class_name SailModel
extends RefCounted
## How a ship moves. Simple rules, not full physics: speed and turning ease toward what the crew asks for.
## Only the host runs this, and so does the simulator.

const PIVOT_RADIANS_PER_SECOND: float = 0.1
const PIVOT_LIMIT: float = PI / 2.0
const FURLED: float = 0.01

var _outline: PackedVector2Array
var _max_speed: float:
	get: return Tuning.number("ship.max_speed")
var _speed_up: float:
	get: return Tuning.number("ship.seconds_to_speed_up")
var _slow_down: float:
	get: return Tuning.number("ship.seconds_to_slow_down")
var _anchor: float:
	get: return Tuning.number("ship.anchor_deceleration")
var _turn: float:
	get: return deg_to_rad(Tuning.number("ship.turn_degrees_per_second"))
var _rudder: float:
	get: return Tuning.number("ship.rudder_per_second")
var _backing: float:
	get: return Tuning.number("ship.backing_speed")
var _clear: float:
	get: return Tuning.number("ship.clear_distance")


func _init(layout: ShipLayout) -> void:
	_outline = layout.outline


## is_blocked is func(point: Vector2) -> bool, true where the ship can't float.
## pace is how fast the water lets it go, as a share of its usual speed.
func step(state: ShipState, delta: float, is_blocked: Callable, pace: float = 1.0) -> void:
	state.rudder = move_toward(state.rudder, state.steer, _rudder * delta)
	if state.aground:
		_back_off(state, delta, is_blocked)
		return
	if state.anchored:
		state.speed = move_toward(state.speed, 0.0, _anchor * delta)
	else:
		var target: float = state.sail * _max_speed * pace
		var seconds: float = _speed_up if target > state.speed else _slow_down
		state.speed = lerpf(state.speed, target, 1.0 - exp(-delta / seconds))
	var heading: float = state.heading + turn_rate(state) * delta
	var position: Vector2 = state.position + Vector2(sin(heading), -cos(heading)) * state.speed * delta
	if touching(position, heading, is_blocked) == 0:
		state.position = position
		state.heading = heading
	elif touching(state.position + state.forward() * state.speed * delta, state.heading, is_blocked) == 0:
		state.position += state.forward() * state.speed * delta
	else:
		state.speed = 0.0
		state.aground = true
		state.backed = 0.0
		state.pivoted = 0.0


## Radians per second, clockwise. A ship needs speed to turn.
func turn_rate(state: ShipState) -> float:
	return state.rudder * _turn * state.speed / _max_speed


## How many points around the hull are over something solid.
func touching(position: Vector2, heading: float, is_blocked: Callable) -> int:
	var count: int = 0
	for corner: Vector2 in _outline:
		if is_blocked.call(position + corner.rotated(heading)):
			count += 1
	return count


## Raising the sail lets a grounded ship drift back until it has room to turn.
## If something is behind it too, it swings toward open water instead.
func _back_off(state: ShipState, delta: float, is_blocked: Callable) -> void:
	if state.sail > FURLED or state.anchored:
		return
	var now: int = touching(state.position, state.heading, is_blocked)
	var back: Vector2 = state.position - state.forward() * _backing * delta
	if state.pivoted == 0.0 and touching(back, state.heading, is_blocked) <= now:
		state.position = back
		state.backed += _backing * delta
	else:
		var heading: float = state.heading + _open_side(state, is_blocked) * PIVOT_RADIANS_PER_SECOND * delta
		# Swinging in a tight spot may need a nudge forward or back to make room.
		for nudge: float in [0.0, 1.0, -1.0]:
			var position: Vector2 = state.position + state.forward() * nudge * _backing * delta
			if touching(position, heading, is_blocked) <= now:
				state.position = position
				state.heading = heading
				break
		state.pivoted += PIVOT_RADIANS_PER_SECOND * delta
	if state.backed >= _clear or state.pivoted >= PIVOT_LIMIT:
		state.aground = false


## 1 if there's more open water to the right of the bow, otherwise -1.
func _open_side(state: ShipState, is_blocked: Callable) -> float:
	var right: int = 0
	var left: int = 0
	for angle: float in [0.6, 1.2]:
		for distance: float in [8.0, 14.0, 20.0, 26.0]:
			right += int(is_blocked.call(state.position + state.forward().rotated(angle) * distance))
			left += int(is_blocked.call(state.position + state.forward().rotated(-angle) * distance))
	return 1.0 if right <= left else -1.0
