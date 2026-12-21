class_name Ship
extends Node3D
## A ship in the world. Its node sits at the drawn pose; players aboard move on its deck copy.

## Longest gap covered by guessing ahead or back between two steps of the ship's rules.
const MAX_GUESS: float = 0.1

var state: ShipState = ShipState.new()
var layout: ShipLayout
var deck: DeckCopy
var sail_sound: AudioStreamPlayer3D

var _model: SailModel
## Updates from the host. Unused on the host itself.
var _buffer: SnapshotBuffer = SnapshotBuffer.new()
var _wheel: Node3D
var _sail: Node3D
var _anchor: Node3D
var _anchor_top: float = 0.0
var _flap: SailFlap = SailFlap.new()

func setup(id: int, ship_layout: ShipLayout) -> void:
	state.id = id
	layout = ship_layout
	_model = SailModel.new(layout)
	deck = DeckCopy.new(layout, id)
	deck.top_level = true
	add_child(deck)
	var model: Node3D = VoxelModels.create(&"sloop")
	add_child(model)
	_wheel = model.find_child("Wheel", true, false)
	_sail = model.find_child("Sail", true, false)
	_anchor = model.find_child("Anchor", true, false)
	_anchor_top = _anchor.position.y
	sail_sound = AudioStreamPlayer3D.new()
	sail_sound.stream = load("res://assets/sounds/sail.wav")
	sail_sound.volume_linear = Tuning.number("sound.sail_loudness")
	sail_sound.unit_size = Tuning.number("sound.sail_full_distance")
	sail_sound.max_distance = Tuning.number("sound.sail_heard_within")
	sail_sound.position = _sail.position
	add_child(sail_sound)


## Host only: moves the ship by its rules.
func simulate(delta: float, time: float, is_blocked: Callable, pace: float) -> void:
	_model.step(state, delta, is_blocked, pace)
	state.time = time


## Everyone but the host: takes in an update.
func receive(update: ShipState) -> void:
	_buffer.push(update.time, update)


## Moves the drawn ship to where it is at this moment.
func update_pose(time: float) -> void:
	if _buffer.size() > 0:
		state = _buffer.sample(time, _blend)
		transform = ShipFloat.pose(state, time)
		return
	var ahead: float = clampf(time - state.time, -MAX_GUESS, MAX_GUESS)
	var shown: ShipState = ShipState.new()
	shown.heading = state.heading + heading_rate() * ahead
	shown.position = state.position + state.forward() * state.speed * ahead
	transform = ShipFloat.pose(shown, time)


func pose() -> Transform3D:
	return transform


## The ship's direction without its rocking, so a tilted deck doesn't turn falling into sliding.
func facing() -> Basis:
	return Basis(Vector3.UP, -state.heading)


## Radians per second, clockwise.
func heading_rate() -> float:
	return 0.0 if state.aground else _model.turn_rate(state)


## How fast a spot on the ship moves through the world.
func velocity_at(world: Vector3) -> Vector3:
	var ahead: Vector2 = state.forward()
	var arm: Vector3 = world - transform.origin
	var spin: Vector3 = Vector3(0.0, -heading_rate(), 0.0)
	return Vector3(ahead.x, 0.0, ahead.y) * state.speed + spin.cross(Vector3(arm.x, 0.0, arm.z))


## Distance from the hull's outline to a spot given relative to the ship; 0 inside it.
func outside_distance(local: Vector3) -> float:
	var at: Vector2 = Vector2(local.x, local.z)
	if Geometry2D.is_point_in_polygon(at, layout.outline):
		return 0.0
	var nearest: float = INF
	for i: int in layout.outline.size():
		var next: Vector2 = layout.outline[(i + 1) % layout.outline.size()]
		nearest = minf(nearest, at.distance_to(Geometry2D.get_closest_point_to_segment(at, layout.outline[i], next)))
	return nearest


func _process(delta: float) -> void:
	_wheel.rotation.z = lerpf(_wheel.rotation.z, -state.rudder * 3.0, 1.0 - exp(-delta * 10.0))
	_sail.scale.y = maxf(state.sail, 0.1)
	# Time 0 means nothing is known about the ship yet.
	if state.time > 0.0 and _flap.starts(state.sail, delta):
		sail_sound.play()
	var depth: float = 3.5 if state.anchored else 0.0
	_anchor.position.y = move_toward(_anchor.position.y, _anchor_top - depth, delta * 4.0)


func _blend(a: ShipState, b: ShipState, weight: float) -> ShipState:
	var mix: ShipState = ShipState.new()
	mix.id = b.id
	mix.time = lerpf(a.time, b.time, weight)
	mix.position = a.position.lerp(b.position, weight)
	mix.heading = lerpf(a.heading, b.heading, weight)
	mix.speed = lerpf(a.speed, b.speed, weight)
	mix.rudder = lerpf(a.rudder, b.rudder, clampf(weight, 0.0, 1.0))
	mix.sail = lerpf(a.sail, b.sail, clampf(weight, 0.0, 1.0))
	mix.anchored = b.anchored
	mix.aground = b.aground
	mix.wheel_holder = b.wheel_holder
	return mix
