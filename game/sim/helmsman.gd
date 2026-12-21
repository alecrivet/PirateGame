class_name Helmsman
extends RefCounted
## Steers a ship toward a place, keeping clear of land. Used by the simulator.

## How far ahead to look for land. A sloop at full speed needs about 32 m to turn.
const LOOK_AHEAD: float = 90.0
const LOOK_STEP: float = 3.0
## Half the width of clear water to keep, on top of the ship itself.
const HALF_WIDTH: float = 7.0
const TURN_STEP: float = PI / 24.0
## Full rudder when this far off course, in radians.
const FULL_RUDDER_AT: float = 0.35


## Returns the rudder, from -1 (left) to 1 (right). is_blocked is func(point: Vector2) -> bool.
static func steer(state: ShipState, target: Vector2, is_blocked: Callable) -> float:
	var away: Vector2 = target - state.position
	var course: float = _clear_course(state, away, is_blocked)
	return clampf(angle_difference(state.heading, course) / FULL_RUDDER_AT, -1.0, 1.0)


## The heading closest to the target's that has open water ahead, or the most open one if none has.
static func _clear_course(state: ShipState, away: Vector2, is_blocked: Callable) -> float:
	var direct: float = atan2(away.x, -away.y)
	var reach: float = minf(LOOK_AHEAD, away.length())
	# Try the side the bow already points to first, so the ship doesn't dither in front of an island.
	var side: float = 1.0 if angle_difference(direct, state.heading) >= 0.0 else -1.0
	var best: float = direct
	var best_open: float = -1.0
	for i: int in 25:
		for turn: float in ([side, -side] if i > 0 else [side]):
			var course: float = direct + turn * i * TURN_STEP
			var open: float = _open_water(state.position, course, reach, is_blocked)
			if open >= reach:
				return course
			if open > best_open:
				best_open = open
				best = course
	return best


static func _open_water(from: Vector2, course: float, reach: float, is_blocked: Callable) -> float:
	var forward: Vector2 = Vector2(sin(course), -cos(course))
	var right: Vector2 = Vector2(-forward.y, forward.x) * HALF_WIDTH
	var distance: float = LOOK_STEP
	while distance < reach:
		var at: Vector2 = from + forward * distance
		# Close enough together that no iceberg fits between.
		for across: float in [0.0, -1.0, 1.0, -0.5, 0.5]:
			if is_blocked.call(at + right * across):
				return distance
		distance += LOOK_STEP
	return reach
