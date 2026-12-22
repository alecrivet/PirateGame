class_name Course
extends RefCounted
## Where a ship or swimmer will be if they carry on as they are now.

## World x and z.
var position: Vector2
## Radians, clockwise seen from above. 0 points to -Z.
var heading: float
var speed: float
## Radians per second, clockwise.
var turning: float = 0.0
## The shape of a ship, or null.
var layout: ShipLayout = null


static func of_ship(state: ShipState, turn_rate: float, shape: ShipLayout) -> Course:
	var course: Course = Course.new()
	course.position = state.position
	course.heading = state.heading
	course.speed = state.speed
	course.turning = turn_rate
	course.layout = shape
	return course


## Of someone who isn't on a ship.
static func of_player(state: PlayerState) -> Course:
	var course: Course = Course.new()
	course.position = Vector2(state.position.x, state.position.z)
	course.heading = -state.yaw
	course.speed = state.speed
	return course


## Where a spot on it will be in the world after this many seconds.
func to_world(spot: Vector2, seconds: float) -> Vector2:
	return _middle(seconds) + spot.rotated(heading + turning * seconds)


## Whether a ship will be less than this many meters from a place after this many seconds.
func covers(place: Vector2, seconds: float, room: float) -> bool:
	var beside: Vector2 = (place - _middle(seconds)).rotated(-heading - turning * seconds)
	var local: Vector3 = Vector3(beside.x, 0.0, beside.y)
	return layout.push_outside(local, room) != local


func _middle(seconds: float) -> Vector2:
	# Going around a bend, it moves as if it had pointed halfway between both ends all along.
	return position + Vector2.UP.rotated(heading + turning * seconds / 2.0) * speed * seconds
