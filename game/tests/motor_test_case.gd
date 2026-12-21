class_name MotorTestCase
extends TestCase
## A player who can be driven by hand, with a flat floor, a ship, and time that follows the physics steps.

const STEP: float = 1.0 / 60.0

var motor: PlayerMotor
var ship: Ship
var time: float = 0.0
var _scenery: Array[Node] = []


func before_each() -> void:
	time = 0.0
	ship = null
	motor = PlayerMotor.new()
	motor.water_height = func(at: Vector3) -> float: return WaveField.height(Vector2(at.x, at.z), time)
	add_child(motor)
	_scenery.append(motor)


func after_each() -> void:
	for node: Node in _scenery:
		node.queue_free()
	_scenery.clear()
	await get_tree().physics_frame
	await get_tree().physics_frame


## A solid block with its top at a height.
func block(center: Vector2, size: Vector2, top: float, thickness: float = 20.0) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(size.x, thickness, size.y)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(center.x, top - thickness / 2.0, center.y)
	add_child(body)
	_scenery.append(body)


func add_ship(speed: float = 0.0, steer: float = 0.0) -> void:
	ship = Ship.new()
	ship.setup(1, ShipLayout.load_file("res://ships/sloop_layout.json"))
	ship.state.speed = speed
	ship.state.sail = speed / 10.0
	ship.state.steer = steer
	add_child(ship)
	ship.update_pose(time)
	motor.ships = {1: ship}
	_scenery.append(ship)


## Steps the world and the player together, as the game does.
func run(seconds: float, input: MoveInput = MoveInput.new(), yaw: float = 0.0, each: Callable = Callable()) -> void:
	for i: int in roundi(seconds / STEP):
		await get_tree().physics_frame
		time += STEP
		if ship != null:
			ship.simulate(STEP, time, func(_point: Vector2) -> bool: return false, 1.0)
			ship.update_pose(time)
		motor.step(input, yaw, STEP)
		input.jump = false
		if each.is_valid():
			each.call()


func walk(direction: Vector2 = Vector2(0, -1), fast: bool = false) -> MoveInput:
	var input: MoveInput = MoveInput.new()
	input.direction = direction
	input.run = fast
	return input


func jump(direction: Vector2 = Vector2.ZERO) -> MoveInput:
	var input: MoveInput = walk(direction)
	input.jump = true
	return input
