class_name Robot
extends Node
## Plays instead of a person, to test the game with a full crew.
## Roles: still, walk, steer, island_a, island_b.

const SPOTS: Array[Vector3] = [
	Vector3(1.0, 1.5, -4.0), Vector3(-1.0, 1.5, -3.0), Vector3(1.4, 1.5, 0.0),
	Vector3(-1.4, 1.5, 1.0), Vector3(1.2, 1.5, 4.5), Vector3(-1.2, 1.5, 5.0),
]
## Pirates change direction this often on land.
const WANDER_SECONDS: float = 1.5

var game: Game
var role: String = "still"

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _goal: Vector3 = SPOTS[0]
var _heading: Vector2 = Vector2.UP
var _next_change: float = 0.0
var _time: float = 0.0
var _clear_of_dock: bool = false


func _ready() -> void:
	_random.seed = hash(Options.text("name"))
	game.started.connect(_on_started)


func _on_started() -> void:
	game.player.read_input = _think
	match role:
		"island_a":
			game.player.place(Transform3D(Basis.IDENTITY, _above(game.ground.dock_transform() * Vector3(0, 0, 25))))
		"island_b":
			game.player.place(Transform3D(Basis.IDENTITY, _above(game.ground.dock_transform() * Vector3(0, 0, -360))))
		"still", "walk":
			var spot: Vector3 = SPOTS[_random.randi_range(0, SPOTS.size() - 1)]
			game.player.board(game.ships[Game.SLOOP], spot)


func _above(at: Vector3) -> Vector3:
	return at + Vector3.UP * 0.2


func _think() -> MoveInput:
	_time += get_physics_process_delta_time()
	match role:
		"walk":
			return _walk_deck()
		"steer":
			return _sail()
		"island_a", "island_b":
			return _wander()
	return MoveInput.new()


func _toward(goal: Vector3) -> MoveInput:
	var input: MoveInput = MoveInput.new()
	var away: Vector3 = goal - game.player.motor.deck_position()
	if Vector2(away.x, away.z).length() > 0.3:
		input.direction = Vector2(away.x, away.z).normalized().rotated(game.player.camera.yaw)
	return input


func _walk_deck() -> MoveInput:
	if game.player.motor.ship == null:
		return MoveInput.new()
	var input: MoveInput = _toward(_goal)
	if _time > _next_change or input.direction == Vector2.ZERO:
		_next_change = _time + 3.0
		_goal = SPOTS[_random.randi_range(0, SPOTS.size() - 1)]
		input.jump = _random.randf() < 0.3
	return input


func _wander() -> MoveInput:
	if _time > _next_change:
		_next_change = _time + WANDER_SECONDS
		_heading = Vector2.from_angle(_random.randf() * TAU)
	var input: MoveInput = MoveInput.new()
	input.direction = _heading
	return input


## Lifts the anchor, sets full sail, takes the wheel, sails clear of the dock, then circles.
func _sail() -> MoveInput:
	var player: Player = game.player
	if player.motor.ship == null:
		return MoveInput.new()
	var ship: Ship = player.motor.ship
	if player.is_steering():
		var input: MoveInput = MoveInput.new()
		var gone: float = ship.state.position.distance_to(game.ground.berth_position(5.0))
		# Once clear, keep circling. Straightening up again would lead back to land.
		_clear_of_dock = _clear_of_dock or gone > 90.0
		input.direction.x = 0.5 if _clear_of_dock else 0.0
		return input
	var job: StringName = &"wheel"
	if ship.state.anchored:
		job = &"anchor"
	elif ship.state.sail < 0.95:
		job = &"sail"
	var move: MoveInput = _toward(ship.layout.points[job])
	# Like a person, use it once it's within reach. The wheel itself blocks the way to the spot behind it.
	if game.interaction.kind == job and _time > _next_change:
		_next_change = _time + 2.0 # Wait to see the result before pressing again.
		game.use()
	return move
