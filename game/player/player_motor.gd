class_name PlayerMotor
extends CharacterBody3D
## Moves one player over land, through water and around ships.
## On land and in water this body is where the player is. Aboard, it moves on the ship's parked
## deck copy instead, and world_position() works out where that is on the real ship.

## Boarded or left a ship; either can be null. Whoever tracks the look direction must convert it.
signal ship_changed(from: Ship, to: Ship)
## Came down on something solid, as if from this many meters up.
signal landed(meters: float)

enum Mode {LAND, SWIM, ABOARD, LADDER}

const HEIGHT: float = 1.8
const RADIUS: float = 0.3
const GROUND_GRIP: float = 40.0
const AIR_GRIP: float = 10.0
const WATER_GRIP: float = 8.0
## Feet this far under the surface leave the head out of the water.
const FLOAT_DEPTH: float = 1.3
const CLIMB_SPEED: float = 2.0
const LADDER_REACH: float = 1.8
## Surfaces up to this far above the feet still count as landing on them.
const FOOT_REACH: float = 0.3
const NEARBY: float = 25.0
## Lower landings than this aren't worth mentioning.
const BUMP: float = 1.0

var mode: Mode = Mode.LAND
## The ship being stood on or climbed, or null.
var ship: Ship = null
var ships: Dictionary[int, Ship] = {}
## Slows walking and running, from 0 to 1. A heavy load does this.
var pace: float = 1.0
## The same for swimming. Thick water does this.
var swim_pace: float = 1.0
## The same for the height of a jump, and it can be above 1.
var spring: float = 1.0
## func(world: Vector3) -> float
var water_height: Callable = func(_at: Vector3) -> float: return 0.0

var _walk: float:
	get: return Tuning.number("player.walk_speed")
var _run: float:
	get: return Tuning.number("player.run_speed")
var _swim: float:
	get: return Tuning.number("player.swim_speed")
var _gravity: float:
	get: return Tuning.number("player.gravity")
var _jump_speed: float:
	get: return sqrt(2.0 * _gravity * Tuning.number("player.jump_height"))
## Feet at the end of the last step, in the world and relative to each nearby ship.
var _was_world: Vector3 = Vector3.ZERO
var _was_local: Dictionary[int, Vector3] = {}


func _init() -> void:
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = HEIGHT
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = HEIGHT / 2.0
	add_child(shape)
	collision_layer = 0
	top_level = true
	floor_snap_length = 0.2


## Puts the player somewhere in the world, off any ship.
func place(world: Vector3) -> void:
	_set_ship(null)
	mode = Mode.LAND
	position = world
	velocity = Vector3.ZERO
	_remember()


## Puts the player on a ship's deck.
func board(target: Ship, local: Vector3) -> void:
	_set_ship(target)
	mode = Mode.ABOARD
	position = target.deck.to_copy(local)
	velocity = Vector3.ZERO
	_remember()


## Where the feet are in the world.
func world_position() -> Vector3:
	return ship.pose() * deck_position() if ship != null else position


## Where the feet are relative to the ship.
func deck_position() -> Vector3:
	return ship.deck.to_local_position(position)


func can_climb(target: Ship) -> bool:
	if ship != null:
		return false
	var local: Vector3 = target.pose().affine_inverse() * position
	var ladder: Vector3 = target.layout.points[&"ladder_bottom"]
	return Vector2(local.x - ladder.x, local.z - ladder.z).length() < LADDER_REACH and local.y < target.layout.deck_height


func climb(target: Ship) -> void:
	if can_climb(target):
		var local: Vector3 = target.pose().affine_inverse() * position
		var ladder: Vector3 = target.layout.points[&"ladder_bottom"]
		_set_ship(target)
		mode = Mode.LADDER
		velocity = Vector3.ZERO
		position = target.deck.to_copy(Vector3(ladder.x, maxf(local.y, ladder.y), ladder.z))


## Slides the player onto a spot on deck, such as behind the wheel.
func settle_at(local: Vector3, delta: float) -> void:
	position = position.move_toward(ship.deck.to_copy(Vector3(local.x, deck_position().y, local.z)), _walk * delta)


## Throws the player, off a ladder too, such as when a gun kicks or something hits them. The push is a speed in the world.
func shove(push: Vector3) -> void:
	if mode == Mode.LADDER:
		mode = Mode.ABOARD
	velocity += ship.facing().inverse() * push if ship != null else push


## Moves one physics step. Yaw is relative to the ship when aboard, otherwise to the world.
func step(input: MoveInput, yaw: float, delta: float) -> void:
	var wish: Vector2 = input.direction.limit_length(1.0).rotated(-yaw)
	match mode:
		Mode.LADDER:
			_climb_step(delta)
			_remember()
			return
		Mode.SWIM:
			_swim_step(wish, input.jump, delta)
		_:
			_walk_step(wish * (_run if input.run else _walk) * pace, input.jump, delta)
	var dropping: float = maxf(-velocity.y, 0.0)
	move_and_slide()
	if mode != Mode.SWIM:
		_land(dropping)
	if mode == Mode.SWIM:
		_keep_out_of_hulls()
	_change_mode()
	_remember()


## Water breaks a fall, however shallow.
func _land(dropping: float) -> void:
	var meters: float = dropping * dropping / (2.0 * _gravity)
	if meters < BUMP or not is_on_floor():
		return
	var world: Vector3 = world_position()
	if world.y >= float(water_height.call(world)):
		landed.emit(meters)


func _walk_step(wish: Vector2, jump: bool, delta: float) -> void:
	var flat: Vector2 = Vector2(velocity.x, velocity.z)
	# Thrown upward, the feet have already left the ground.
	if is_on_floor() and velocity.y <= 0.0:
		flat = flat.move_toward(wish, GROUND_GRIP * delta)
		if jump:
			velocity.y = _jump_speed * sqrt(spring)
	elif wish != Vector2.ZERO:
		# Without input, a jump keeps its speed, including a ship's.
		flat = flat.move_toward(wish, AIR_GRIP * delta)
	velocity.y -= _gravity * delta
	velocity = Vector3(flat.x, velocity.y, flat.y)


func _swim_step(wish: Vector2, jump: bool, delta: float) -> void:
	var flat: Vector2 = Vector2(velocity.x, velocity.z).move_toward(wish * _swim * swim_pace, WATER_GRIP * delta)
	var depth: float = float(water_height.call(position)) - position.y
	var lift: float = clampf((depth - FLOAT_DEPTH) * 4.0, -_swim, _swim)
	velocity.y = move_toward(velocity.y, lift, _gravity * delta)
	if depth > FLOAT_DEPTH / 2.0:
		if jump:
			velocity.y = _jump_speed * 0.8
		elif is_on_wall() and wish != Vector2.ZERO:
			# Rise over underwater ledges, so nobody is stuck against a blocky shore.
			velocity.y = _swim
	velocity = Vector3(flat.x, velocity.y, flat.y)


func _climb_step(delta: float) -> void:
	var local: Vector3 = deck_position()
	var top: Vector3 = ship.layout.points[&"ladder_top"]
	if local.y < top.y:
		local.y = minf(local.y + CLIMB_SPEED * delta, top.y)
	else:
		local = local.move_toward(top, CLIMB_SPEED * delta)
	position = ship.deck.to_copy(local)
	if local.is_equal_approx(top):
		mode = Mode.ABOARD


func _keep_out_of_hulls() -> void:
	for other: Ship in _nearby_ships():
		var pose: Transform3D = other.pose()
		var local: Vector3 = pose.affine_inverse() * position
		var moved: Vector3 = other.layout.push_outside(local, RADIUS)
		if moved != local:
			position = pose * moved


# --- Changing between land, water and ships ---

func _change_mode() -> void:
	if mode == Mode.ABOARD and is_on_floor():
		return
	var world: Vector3 = world_position()
	var probe: BoardingProbe = BoardingProbe.new()
	probe.rising = velocity.y > 0.0
	probe.water_gap = world.y - float(water_height.call(world))
	var target: Ship = ship
	if mode == Mode.ABOARD:
		var land_y: float = _surface(_was_world, world)
		probe.land_gap = world.y - land_y
		var local: Vector3 = deck_position()
		probe.outside_distance = ship.outside_distance(local)
		if is_finite(land_y):
			probe.deck_gap = local.y - (_surface(position, position) - ship.deck.position.y)
	else:
		if is_on_floor():
			probe.land_gap = 0.0
		else:
			for other: Ship in _nearby_ships():
				var now: Vector3 = other.pose().affine_inverse() * world
				var before: Vector3 = _was_local.get(other.state.id, now)
				var deck_y: float = _surface(other.deck.to_copy(before), other.deck.to_copy(now)) - other.deck.position.y
				if now.y - deck_y < probe.deck_gap:
					probe.deck_gap = now.y - deck_y
					target = other
	var next: Mode = Boarding.decide(mode, probe)
	if next == mode:
		return
	if next == Mode.ABOARD:
		_get_on(target, world, probe.deck_gap)
	elif mode == Mode.ABOARD:
		_get_off(world, probe.land_gap if next == Mode.LAND and probe.land_gap <= 0.0 else 0.0)
	mode = next


func _get_on(target: Ship, world: Vector3, gap: float) -> void:
	var pose: Transform3D = target.pose()
	var local: Vector3 = pose.affine_inverse() * world
	velocity = target.facing().inverse() * (velocity - target.velocity_at(world))
	velocity.y = minf(velocity.y, 0.0)
	_set_ship(target)
	position = target.deck.to_copy(local - Vector3(0.0, gap, 0.0))


func _get_off(world: Vector3, gap: float) -> void:
	velocity = ship.facing() * velocity + ship.velocity_at(world)
	_set_ship(null)
	position = world - Vector3(0.0, gap, 0.0)


## Height of the first floor passed while going from before to now, or -INF.
func _surface(before: Vector3, now: Vector3) -> float:
	var from: Vector3 = Vector3(now.x, maxf(before.y, now.y) + FOOT_REACH, now.z)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, now + Vector3.DOWN * 0.01)
	query.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7:
		return -INF
	return (hit["position"] as Vector3).y


func _nearby_ships() -> Array[Ship]:
	var near: Array[Ship] = []
	for other: Ship in ships.values():
		if other.pose().origin.distance_to(position) < NEARBY:
			near.append(other)
	return near


func _set_ship(next: Ship) -> void:
	if next != ship:
		var before: Ship = ship
		ship = next
		ship_changed.emit(before, next)


func _remember() -> void:
	_was_world = world_position()
	_was_local.clear()
	if ship == null:
		for other: Ship in _nearby_ships():
			_was_local[other.state.id] = other.pose().affine_inverse() * position
