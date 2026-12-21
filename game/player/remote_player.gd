class_name RemotePlayer
extends Node3D
## Another person's pirate, drawn smoothly from the updates they send.

## After lost updates, a wrong guess is put right at this speed (m/s) instead of in one jump.
const CATCH_UP: float = 3.0
## Anything farther than this is a real change of place, so it isn't smoothed.
const TELEPORT: float = 4.0

## The newest update, or null.
var latest: PlayerState = null
var visual: PirateVisual = PirateVisual.new()
var ships: Dictionary[int, Ship] = {}
## The moment last drawn.
var drawn_time: float = -INF

var _buffer: SnapshotBuffer = SnapshotBuffer.new()
var _name: Label3D = Label3D.new()
## How far they're drawn from where the updates say, while catching up.
var _offset: Vector3 = Vector3.ZERO


func _init() -> void:
	add_child(visual)
	_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name.position.y = 2.3
	_name.pixel_size = 0.006
	_name.outline_size = 12
	_name.no_depth_test = true
	add_child(_name)


func setup(info: PlayerInfo) -> void:
	_name.text = info.name
	visual.set_color_index(info.color_index)


func push(state: PlayerState) -> void:
	if latest != null and state.time <= latest.time:
		return
	if latest != null and state.ship_id != latest.ship_id:
		# Rewrite where they were in terms of where they are now, so they don't jump across.
		_buffer.map_values(func(old: PlayerState) -> PlayerState: return _convert(old, state.ship_id))
		_offset = _facing(state.ship_id).inverse() * _facing(latest.ship_id) * _offset
	latest = state
	var before: PlayerState = shown_at(drawn_time)
	_buffer.push(state.time, state)
	if before != null:
		_offset += before.position - shown_at(drawn_time).position
		if _offset.length() > TELEPORT:
			_offset = Vector3.ZERO


## Where to draw them at this moment, relative to their ship if they're on one.
func shown_at(time: float) -> PlayerState:
	return _buffer.sample(time, _blend)


func draw(time: float, delta: float) -> void:
	var state: PlayerState = shown_at(time)
	# Not delta: a pause in the middle of a frame makes the two differ.
	_offset = _offset.move_toward(Vector3.ZERO, CATCH_UP * maxf(time - drawn_time, 0.0))
	drawn_time = time
	visible = state != null and (state.ship_id < 0 or ships.has(state.ship_id))
	if not visible:
		return
	var local: Transform3D = Transform3D(Basis(Vector3.UP, state.yaw), state.position + _offset)
	var ship: Ship = ships.get(state.ship_id)
	transform = ship.pose() * local if ship != null else local
	var steering: bool = ship != null and ship.state.wheel_holder == state.id
	visual.show_state(state.mode, state.speed, not state.airborne, delta, steering)


func _facing(ship_id: int) -> Basis:
	return ships[ship_id].facing() if ships.has(ship_id) else Basis.IDENTITY


func _blend(a: PlayerState, b: PlayerState, weight: float) -> PlayerState:
	var mix: PlayerState = PlayerState.new()
	mix.id = b.id
	mix.mode = b.mode
	mix.ship_id = b.ship_id
	mix.airborne = b.airborne
	mix.position = a.position.lerp(b.position, weight)
	mix.yaw = lerp_angle(a.yaw, b.yaw, weight)
	mix.speed = lerpf(a.speed, b.speed, clampf(weight, 0.0, 1.0))
	return mix


func _convert(old: PlayerState, ship_id: int) -> PlayerState:
	var world: Vector3 = old.position
	var yaw: float = old.yaw
	if ships.has(old.ship_id):
		world = ships[old.ship_id].pose() * old.position
		yaw -= ships[old.ship_id].state.heading
	var changed: PlayerState = PlayerState.new()
	changed.id = old.id
	changed.time = old.time
	changed.mode = old.mode
	changed.speed = old.speed
	changed.airborne = old.airborne
	changed.ship_id = ship_id
	changed.position = world
	changed.yaw = yaw
	if ships.has(ship_id):
		changed.position = ships[ship_id].pose().affine_inverse() * world
		changed.yaw = yaw + ships[ship_id].state.heading
	return changed
