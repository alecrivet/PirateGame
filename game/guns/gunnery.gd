class_name Gunnery
extends Node3D
## Firing. Anyone may ask to, but the host decides whether a gun goes off, whom it hits and how hard
## they're thrown. Everyone flies the same pellets to see them.

## A gun went off here.
signal fired(shooter: int, kind: GunKind, from: Vector3, aim: Vector3)
signal burst(kind: GunKind, at: Vector3)

## Shots leave from this far above the feet.
const CHEST: float = 1.35
## Pellets hit anyone this close to their path.
const GIRTH: float = 0.45
## Whoever is thrown also goes up by this share, or their feet would just drag.
const LIFT: float = 0.45
## Nobody is thrown faster than this, however many pellets hit.
const FASTEST: float = 18.0
## The network may bring two shots a little closer together than they were fired.
const LEEWAY: float = 0.1
const FARTHEST_AIM: float = 150.0
const DEEPEST: float = -60.0

var game: Game

var _shots: Dictionary[int, Array] = {}
var _shooters: Dictionary[int, int] = {}
var _last_shot: int = 0
## Host only: when each player's guns are loaded again, by kind.
var _ready_at: Dictionary[int, Dictionary] = {}
## When this player's own guns are, to show it.
var _own_ready_at: Dictionary[StringName, float] = {}
var _time: float = 0.0
## Where ships were one step ago, as whatever flies past them moves relative to them.
var _ships_before: Dictionary[int, Transform3D] = {}
var _thrown: Dictionary[int, Vector3] = {}


func _init(owner_game: Game) -> void:
	name = "Gunnery"
	game = owner_game
	game.net.left.connect(func(_reason: String) -> void:
		_shots.clear()
		_shooters.clear()
		_ready_at.clear()
		_own_ready_at.clear())
	game.net.player_removed.connect(func(id: int) -> void: _ready_at.erase(id))
	# Finds any mistake in the data now, not when someone first fires.
	GunCatalog.kinds()


## How an item shoots, or null if it doesn't, or if guns are switched off in this game.
func gun(id: StringName) -> GunKind:
	return GunCatalog.kind(id) if game.net.features.on(&"guns") else null


# --- This player ---

## The gun in this player's hands, or null.
func own_gun() -> GunKind:
	return gun(game.hands.held_by(game.net.my_id()))


## From 0, just fired, to 1, loaded.
func loaded() -> float:
	var own: GunKind = own_gun()
	if own == null:
		return 0.0
	return clampf(1.0 - (_own_ready_at.get(own.id, 0.0) - _time) / own.reload, 0.0, 1.0)


func pull_trigger() -> void:
	if game.player != null and own_gun() != null and loaded() >= 1.0 and not _is_busy(game.player.current_state(0.0)):
		_fire.rpc_id(1, own_gun().id, _own_aim())


## From the chest to whatever is in the middle of the screen, as the camera looks past the shoulder.
func _own_aim() -> Vector3:
	var camera: CameraRig = game.player.camera
	var ahead: Vector3 = -camera.basis.z
	# Nothing between the camera and the player counts.
	var from: Vector3 = camera.position + ahead * camera.distance
	var hit: Impact = trace(from, from + ahead * FARTHEST_AIM)
	var target: Vector3 = hit.position if hit != null else from + ahead * FARTHEST_AIM
	var aim: Vector3 = target - (game.player.motor.world_position() + Vector3.UP * CHEST)
	# Right in front of a wall, that spot can be beside or behind the player.
	return aim.normalized() if aim.dot(ahead) > 0.5 else ahead


## Hands are full at the wheel and on a ladder.
func _is_busy(state: PlayerState) -> bool:
	if state.mode == PlayerMotor.Mode.LADDER or not game.conditions.able(state.id):
		return true
	return game.ships.has(state.ship_id) and game.ships[state.ship_id].state.wheel_holder == state.id


# --- Deciding, on the host ---

@rpc("any_peer", "call_local", "reliable")
func _fire(id: StringName, aim: Vector3) -> void:
	var asker: int = multiplayer.get_remote_sender_id()
	var kind: GunKind = gun(id)
	var state: PlayerState = game.state_of(asker)
	if not game.net.is_host() or kind == null or state == null or game.hands.held_by(asker) != id or _is_busy(state):
		return
	if not aim.is_finite() or aim.length() < 0.5:
		return
	var ready_at: Dictionary = _ready_at.get_or_add(asker, {})
	if _time < ready_at.get(id, 0.0) - LEEWAY:
		return
	ready_at[id] = _time + kind.reload
	aim = aim.normalized()
	var from: Vector3 = game.world_place(state) + Vector3.UP * CHEST
	var ship: Ship = game.ships.get(state.ship_id)
	_last_shot += 1
	_shoot.rpc(_last_shot, asker, id, from, aim, ship.velocity_at(from) if ship != null else Vector3.ZERO, game.clock.now())
	_throw(asker, -aim * kind.kick)


func _throw(player: int, push: Vector3) -> void:
	_thrown[player] = _thrown.get(player, Vector3.ZERO) + push


## Tells everyone who was pushed in this step, all at once.
func _throw_everyone() -> void:
	for player: int in _thrown:
		if game.net.players.has(player):
			var push: Vector3 = _thrown[player]
			push.y += Vector2(push.x, push.z).length() * LIFT
			_be_thrown.rpc_id(player, push.limit_length(FASTEST))
	_thrown.clear()


func _hit_people(pellet: Pellet, from: Vector3, shooter: int) -> void:
	for player: int in game.net.players:
		var state: PlayerState = game.state_of(player)
		if player == shooter or state == null:
			continue
		var feet: Vector3 = game.world_place(state)
		var closest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
				from, pellet.position, feet + Vector3.UP * GIRTH, feet + Vector3.UP * (PlayerMotor.HEIGHT - GIRTH))
		if closest[0].distance_to(closest[1]) <= GIRTH:
			pellet.position = closest[0]
			pellet.stop()
			if pellet.end == Pellet.End.STOPPED:
				_throw(player, pellet.velocity.normalized() * pellet.kind.push)
				_hurt(player, pellet.kind, 1.0)
			return


func _burst_at(kind: GunKind, at: Vector3) -> void:
	for player: int in game.net.players:
		var state: PlayerState = game.state_of(player)
		if state == null:
			continue
		var away: Vector3 = game.world_place(state) + Vector3.UP * (PlayerMotor.HEIGHT / 2.0) - at
		var share: float = 1.0 - away.length() / kind.blast
		if share > 0.0:
			_throw(player, away.normalized() * kind.push * sqrt(share))
			_hurt(player, kind, sqrt(share))


func _hurt(player: int, kind: GunKind, share: float) -> void:
	var much: float = share * Tuning.number("matter.shot_harm")
	for place: String in kind.hit:
		var liters: Dictionary[StringName, float] = {}
		for id: String in kind.hit[place]:
			liters[StringName(id)] = kind.hit[place][id] * much
		if much > 0.0:
			game.conditions.pour(ConditionWorld.player(player), StringName(place), liters)


# --- On every PC ---

@rpc("authority", "call_local", "reliable")
func _shoot(number: int, shooter: int, id: StringName, from: Vector3, aim: Vector3, carried: Vector3, time: float) -> void:
	var kind: GunKind = GunCatalog.kind(id)
	var pellets: Array[Pellet] = []
	for way: Vector3 in Pellet.scatter(kind, aim, number):
		pellets.append(Pellet.new(kind, from, way * kind.speed + carried))
	_shots[number] = pellets
	_shooters[number] = shooter
	if shooter == game.net.my_id():
		_own_ready_at[id] = _time + kind.reload
		game.player.face(aim)
	fired.emit(shooter, kind, from, aim)
	# It left a moment ago on the host, and must burst here at about the same time.
	for i: int in floori(clampf(game.clock.now() - time, 0.0, 0.3) / Pellet.STEP):
		_fly(number, Pellet.STEP)


@rpc("authority", "call_local", "reliable")
func _burst(number: int, id: StringName, at: Vector3) -> void:
	_shots.erase(number)
	_shooters.erase(number)
	burst.emit(GunCatalog.kind(id), at)


@rpc("authority", "call_local", "reliable")
func _be_thrown(push: Vector3) -> void:
	if game.player != null:
		game.player.motor.shove(push)


## Every pellet in the air, to draw them.
func flying() -> Array[Pellet]:
	var found: Array[Pellet] = []
	for number: int in _shots:
		for pellet: Pellet in _shots[number]:
			if pellet.end == Pellet.End.FLYING:
				found.append(pellet)
	return found


func _physics_process(delta: float) -> void:
	_time += delta
	for number: int in _shots.keys():
		_fly(number, delta)
	for ship: Ship in game.ships.values():
		_ships_before[ship.state.id] = ship.pose()
	if game.net.is_host():
		_throw_everyone()


func _fly(number: int, delta: float) -> void:
	var over: bool = true
	for pellet: Pellet in _shots[number]:
		if pellet.end != Pellet.End.FLYING:
			continue
		var from: Vector3 = pellet.position
		pellet.step(delta, trace)
		if pellet.position.y < DEEPEST:
			pellet.stop()
		if game.net.is_host():
			_hit_people(pellet, from, _shooters[number])
			if pellet.end == Pellet.End.BURST:
				_burst_at(pellet.kind, pellet.position)
				_burst.rpc(number, pellet.kind.id, pellet.position)
				return
		over = over and pellet.end != Pellet.End.FLYING
	if over:
		_shots.erase(number)
		_shooters.erase(number)


## The first solid thing or water surface between two places, or null.
## Ships are solid only in their unseen deck copies, so the path is tried against each of those.
func trace(from: Vector3, to: Vector3) -> Impact:
	var best: Impact = null
	var hit: Dictionary = _ray(from, to)
	if not hit.is_empty():
		best = Impact.new(hit["position"], hit["normal"])
	for ship: Ship in game.ships.values():
		if Geometry3D.get_closest_point_to_segment(ship.pose().origin, from, to).distance_to(ship.pose().origin) > PlayerMotor.NEARBY:
			continue
		var before: Transform3D = _ships_before.get(ship.state.id, ship.pose())
		hit = _ray(ship.deck.to_copy(before.affine_inverse() * from), ship.deck.to_copy(ship.pose().affine_inverse() * to))
		if not hit.is_empty():
			var at: Vector3 = ship.pose() * ship.deck.to_local_position(hit["position"])
			if best == null or from.distance_to(at) < from.distance_to(best.position):
				best = Impact.new(at, ship.pose().basis * (hit["normal"] as Vector3), ship.velocity_at(at))
	var above: float = from.y - _sea(from)
	var below: float = to.y - _sea(to)
	if above >= 0.0 and below < 0.0:
		var at: Vector3 = from.lerp(to, above / (above - below))
		if best == null or from.distance_to(at) < from.distance_to(best.position):
			best = Impact.new(at, Vector3.UP)
	return best


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))


func _sea(at: Vector3) -> float:
	return WaveField.height(Vector2(at.x, at.z), game.clock.render_time())
