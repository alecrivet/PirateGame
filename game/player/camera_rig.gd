class_name CameraRig
extends Camera3D
## Follows the player from behind. On a ship it turns with the ship but only partly rocks with it.

const NEAREST: float = 2.0
const FARTHEST: float = 12.0
const HEAD: float = 1.7
const MAX_PITCH: float = 1.45
## Radians turned for each dot the mouse moves, at mouse speed 1.
const TURN: float = 0.0025

## Relative to the ship when aboard.
var yaw: float = 0.0
var pitch: float = -0.25
var distance: float = 6.0
## How far the camera stands to the right, to aim past the player.
var shoulder: float = 0.0


func _init() -> void:
	far = 3000.0
	top_level = true


func turn(mouse: Vector2) -> void:
	var speed: float = TURN * Settings.number(&"mouse_speed")
	yaw = wrapf(yaw - mouse.x * speed, -PI, PI)
	pitch = clampf(pitch - mouse.y * speed, -MAX_PITCH, 0.9)


func zoom(steps: float) -> void:
	distance = clampf(distance + steps, NEAREST, FARTHEST)


## Boarding or leaving a ship must not swing the view, so the angle is converted.
func change_ship(from: Ship, to: Ship) -> void:
	if from != null:
		yaw -= from.state.heading
	if to != null:
		yaw += to.state.heading
	yaw = wrapf(yaw, -PI, PI)


func follow(feet: Vector3, ship: Ship) -> void:
	var base: Basis = Basis.IDENTITY
	if ship != null:
		base = Basis(ship.facing().get_rotation_quaternion().slerp(ship.pose().basis.get_rotation_quaternion(), Settings.number(&"ship_rocking")))
	basis = base * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var head: Vector3 = feet + base.y * HEAD
	var wanted: Vector3 = head + basis.z * distance + basis.x * shoulder
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(head, wanted)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		wanted = head + head.direction_to(wanted) * maxf(head.distance_to(hit["position"]) - 0.3, 0.3)
	position = wanted
