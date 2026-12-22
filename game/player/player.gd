class_name Player
extends Node3D
## This PC's own player: takes input, moves, and draws the pirate and camera.

const LOWEST: float = -50.0
## The camera steps aside this far while aiming a gun.
const SHOULDER: float = 0.9
## Seconds the player keeps facing where they shot.
const FACE_SHOT: float = 0.8

var id: int = 0
var motor: PlayerMotor = PlayerMotor.new()
var camera: CameraRig = CameraRig.new()
var visual: PirateVisual = PirateVisual.new()
## func() -> MoveInput. Robots and tests replace this.
var read_input: Callable = _read_keyboard
var ground: Ground
var frozen: bool = true
var aiming: bool = false
## How many degrees they wander off course, walking or steering.
var stagger: float = 0.0

## Thrown off the wheel, though this PC may not have heard yet that it's free.
var _off_wheel: bool = false
var _facing: float = 0.0
var _wander: float = 0.0
var _speed: float = 0.0
var _face_shot: float = 0.0
var _last_ship: Ship = null
var _before: Vector3 = Vector3.ZERO
var _after: Vector3 = Vector3.ZERO


func _init() -> void:
	add_child(motor)
	add_child(camera)
	add_child(visual)
	motor.ship_changed.connect(_on_ship_changed)


func is_steering() -> bool:
	return _holds_wheel() and not _off_wheel


## Something hit the player: throws them, and off the wheel if they had it.
func shove(push: Vector3) -> void:
	_off_wheel = true
	motor.shove(push)


## Runs one physics step. Returns what the player asked for, so steering can use it.
func step(delta: float) -> MoveInput:
	if frozen:
		if not ground.is_ready_at(motor.world_position()):
			return MoveInput.new()
		frozen = false
	_off_wheel = _off_wheel and _holds_wheel()
	var input: MoveInput = _sway(read_input.call(), delta)
	# No spring, no jumping, not even out of the water.
	input.jump = input.jump and motor.spring > 0.0
	var asked: MoveInput = input
	if is_steering():
		input = MoveInput.new()
		_facing = 0.0
		motor.settle_at(motor.ship.layout.points[&"wheel"], delta)
	elif _face_shot > 0.0:
		_face_shot -= delta
	elif input.direction != Vector2.ZERO:
		_facing = lerp_angle(_facing, camera.yaw + atan2(-input.direction.x, -input.direction.y), 1.0 - exp(-delta * 14.0))
	motor.step(input, camera.yaw, delta)
	_speed = Vector2(motor.velocity.x, motor.velocity.z).length()
	_catch_fall()
	_before = _after
	_after = _own_position()
	return asked


## Bends what someone asks for, first one way and then the other, so they can fight it.
func _sway(input: MoveInput, delta: float) -> MoveInput:
	if stagger == 0.0:
		return input
	_wander += delta
	var angle: float = deg_to_rad(stagger) * (sin(_wander * 1.3) + sin(_wander * 2.1)) / 2.0
	var bent: MoveInput = MoveInput.new()
	bent.direction = input.direction.rotated(angle)
	if is_steering():
		bent.direction = Vector2(clampf(input.direction.x + sin(angle), -1.0, 1.0), input.direction.y)
	bent.run = input.run
	bent.jump = input.jump
	return bent


## Draws between the last two steps, so motion is smooth at any frame rate.
func draw(delta: float) -> void:
	var fraction: float = Engine.get_physics_interpolation_fraction()
	var shown: Transform3D = Transform3D(Basis(Vector3.UP, _facing), _before.lerp(_after, fraction))
	if motor.ship != null:
		shown = motor.ship.pose() * shown
	visual.transform = shown
	visual.show_state(motor.mode, _speed, _on_ground(), delta, is_steering())
	camera.shoulder = lerpf(camera.shoulder, SHOULDER if aiming and not is_steering() else 0.0, 1.0 - exp(-delta * 10.0))
	camera.follow(shown.origin, motor.ship)


## Turns to where a shot went.
func face(aim: Vector3) -> void:
	_facing = atan2(-aim.x, -aim.z) + (motor.ship.state.heading if motor.ship != null else 0.0)
	_face_shot = FACE_SHOT


func place(world: Transform3D) -> void:
	motor.place(world.origin)
	camera.yaw = world.basis.get_euler().y
	_facing = camera.yaw
	_jump_cut()
	frozen = true


func board(ship: Ship, local: Vector3) -> void:
	motor.board(ship, local)
	camera.yaw = 0.0
	_facing = 0.0
	_jump_cut()
	frozen = false


func current_state(time: float) -> PlayerState:
	var state: PlayerState = PlayerState.new()
	state.id = id
	state.time = time
	state.mode = motor.mode
	state.ship_id = motor.ship.state.id if motor.ship != null else -1
	state.position = _own_position()
	state.yaw = _facing
	state.speed = _speed
	state.airborne = not _on_ground()
	return state


func _holds_wheel() -> bool:
	return motor.ship != null and motor.ship.state.wheel_holder == id


## Relative to the ship when on one.
func _own_position() -> Vector3:
	return motor.deck_position() if motor.ship != null else motor.position


func _on_ground() -> bool:
	return motor.is_on_floor() or frozen


func _catch_fall() -> void:
	if motor.world_position().y > LOWEST:
		return
	if is_instance_valid(_last_ship):
		board(_last_ship, _last_ship.layout.points[&"spawn"])
	else:
		place(ground.dock_spawn())


func _on_ship_changed(from: Ship, to: Ship) -> void:
	camera.change_ship(from, to)
	if from != null:
		_facing -= from.state.heading
	if to != null:
		_facing += to.state.heading
	_last_ship = to if to != null else (from if motor.mode == PlayerMotor.Mode.ABOARD else null)
	_jump_cut.call_deferred()


## Forgets the previous position, so nothing is drawn sliding between two unrelated places.
func _jump_cut() -> void:
	_after = _own_position()
	_before = _after


func _read_keyboard() -> MoveInput:
	var input: MoveInput = MoveInput.new()
	if not MouseGrab.is_held():
		return input
	input.direction = Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	input.run = Input.is_physical_key_pressed(KEY_SHIFT)
	input.jump = Input.is_physical_key_pressed(KEY_SPACE)
	return input
