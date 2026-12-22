class_name Prey
extends RefCounted
## A player, as creatures see them.

var mode: PlayerMotor.Mode
## Their own when swimming, otherwise their ship's.
var course: Course
## Where they stand on it.
var spot: Vector2 = Vector2.ZERO


func _init(state: PlayerState, moves: Course) -> void:
	mode = state.mode
	course = moves
	if state.ship_id >= 0:
		spot = Vector2(state.position.x, state.position.z)


## World x and z after this many seconds.
func place_in(seconds: float) -> Vector2:
	return course.to_world(spot, seconds)
