class_name Throwing
extends Node3D
## Throwing what you hold, and catching it. The host decides who throws, who catches and who gets
## bonked. In the air an item is in nobody's backpack; where it comes down it's an ordinary dropped item.

signal thrown(player: int, item: ThrownItem)
signal reached_out(player: int)
signal caught(player: int, at: Vector3)
signal bonked(player: int, at: Vector3)

## Your own throw can come back to you after this long, but doesn't hit you as it leaves.
const LEAVES_HAND: float = 0.35
## The network may bring two throws a little closer together than they were made.
const LEEWAY: float = 0.1

var game: Game
var flying: Dictionary[int, ThrownItem] = {}

var _last: int = 0
var _time: float = 0.0
## Host only: when each player may throw again, and since when their hands are out to catch.
var _ready_at: Dictionary[int, float] = {}
var _hands_out: Dictionary[int, float] = {}


func _init(owner_game: Game) -> void:
	name = "Throwing"
	game = owner_game
	game.net.left.connect(func(_reason: String) -> void:
		for number: int in flying.keys():
			_forget(number)
		_ready_at.clear()
		_hands_out.clear())
	game.net.player_removed.connect(func(id: int) -> void:
		_ready_at.erase(id)
		_hands_out.erase(id))
	game.drawn.connect(func() -> void:
		for item: ThrownItem in flying.values():
			item.draw())


# --- This player ---

## Whether this player could throw what they hold right now.
func can_throw() -> bool:
	return (game.net.features.on(&"throwing") and game.player != null
			and game.hands.held_by(game.net.my_id()) != &"" and not game.digging.digs(game.hands.held_by(game.net.my_id()))
			and not game.guns._is_busy(game.player.current_state(0.0)))


func throw() -> void:
	if can_throw():
		var kind: StringName = game.hands.held_by(game.net.my_id())
		_ask_throw.rpc_id(1, kind, _own_aim(ItemCatalog.kind(kind)))


## The use key catches whatever is flying at you, before anything else it could do.
func choose(otherwise: Interaction) -> Interaction:
	if game.guns._is_busy(game.player.current_state(0.0)):
		return otherwise
	var chest: Vector3 = game.player.motor.world_position() + Vector3.UP * Gunnery.CHEST
	var carried: Vector3 = _carried(game.player.current_state(0.0), chest)
	for item: ThrownItem in flying.values():
		if _may_touch(item, game.net.my_id()) and comes_near(item.flight.position - chest, item.flight.velocity - carried):
			return Interaction.new(&"catch", null, "Catch the %s!" % item.stack.words())
	return otherwise


## Whether something this far from your chest, moving like this, will soon be close enough to catch.
static func comes_near(away: Vector3, velocity: Vector3) -> bool:
	var pull: Vector3 = Vector3.DOWN * Tuning.number("throwing.drop") / 2.0
	var steps: int = 14
	for i: int in steps + 1:
		var t: float = Tuning.number("throwing.warn_seconds") * i / steps
		if (away + velocity * t + pull * t * t).length() < Tuning.number("throwing.catch_reach"):
			return true
	return false


func reach_out() -> void:
	_ask_reach.rpc_id(1)


## Where the camera looks, and a little up. Close to a friend it's a throw that gets to them.
func _own_aim(kind: ItemKind) -> Vector3:
	var camera: CameraRig = game.player.camera
	var ahead: Vector3 = -camera.basis.z
	var from: Vector3 = game.player.motor.world_position() + Vector3.UP * Gunnery.CHEST
	var best: Vector3 = Vector3.ZERO
	var closest: float = deg_to_rad(Tuning.number("throwing.help_degrees"))
	for id: int in game.remotes:
		var state: PlayerState = game.state_of(id)
		if state == null:
			continue
		var chest: Vector3 = game.world_place(state) + Vector3.UP * Gunnery.CHEST
		var off: float = ahead.angle_to(chest - camera.position)
		if off < closest:
			var moving: Vector3 = _carried(state, chest) - _carried(game.player.current_state(0.0), from)
			var aim: Vector3 = aim_at(chest - from, moving, speed_of(kind), Tuning.number("throwing.drop"))
			if aim != Vector3.ZERO:
				best = aim
				closest = off
	if best != Vector3.ZERO:
		return best
	return ahead.rotated(camera.basis.x, minf(deg_to_rad(Tuning.number("throwing.loft_degrees")), ahead.angle_to(Vector3.UP)))


## Heavy things don't go far.
static func speed_of(kind: ItemKind) -> float:
	return Tuning.number("throwing.speed") / (1.0 + kind.weight / Tuning.number("throwing.heavy"))


## The flatter way to throw so it arrives this far away, at something that moves, or ZERO if it's too far.
static func aim_at(away: Vector3, moving: Vector3, speed: float, drop: float) -> Vector3:
	var aim: Vector3 = Vector3.ZERO
	var target: Vector3 = away
	for i: int in 4:
		var flat: float = Vector2(target.x, target.z).length()
		var root: float = speed ** 4 - drop * (drop * flat * flat + 2.0 * target.y * speed * speed)
		if flat < 0.01 or root < 0.0:
			return Vector3.ZERO
		var angle: float = atan((speed * speed - sqrt(root)) / (drop * flat))
		aim = Vector3(target.x / flat * cos(angle), sin(angle), target.z / flat * cos(angle))
		target = away + moving * (flat / (speed * cos(angle)))
	return aim


# --- Deciding, on the host ---

@rpc("any_peer", "call_local", "reliable")
func _ask_throw(kind: StringName, aim: Vector3) -> void:
	var asker: int = multiplayer.get_remote_sender_id()
	var state: PlayerState = game.state_of(asker)
	if not game.net.is_host() or not game.net.features.on(&"throwing") or state == null or game.guns._is_busy(state):
		return
	if not aim.is_finite() or aim.length() < 0.5 or _time < _ready_at.get(asker, 0.0) - LEEWAY:
		return
	var stack: ItemStack = game.items.take_one(asker, game.hands.slot_of(asker), kind)
	if stack == null:
		return
	_ready_at[asker] = _time + Tuning.number("throwing.rest_seconds")
	var from: Vector3 = game.world_place(state) + Vector3.UP * Gunnery.CHEST
	var velocity: Vector3 = aim.normalized() * speed_of(ItemCatalog.kind(kind)) + _carried(state, from)
	launch(asker, stack, from, velocity)


## Sends an item flying, whatever threw it. It must be out of every backpack already. Only for the host.
func launch(player: int, stack: ItemStack, from: Vector3, velocity: Vector3) -> void:
	_last += 1
	_throw.rpc(_last, player, stack.to_data(), from, velocity, game.clock.now())


@rpc("any_peer", "call_local", "reliable")
func _ask_reach() -> void:
	var asker: int = multiplayer.get_remote_sender_id()
	var state: PlayerState = game.state_of(asker)
	if not game.net.is_host() or state == null or game.guns._is_busy(state):
		return
	# Hammering the key must not keep the hands out all the time.
	var whole: float = Tuning.number("throwing.catch_seconds") + Tuning.number("throwing.catch_rest_seconds")
	if _time >= _hands_out.get(asker, -INF) + whole:
		_hands_out[asker] = _time
		_reach.rpc(asker)


## Whoever has their hands out catches it from farther away than it would hit them.
func _meet_people(item: ThrownItem, from: Vector3) -> void:
	for player: int in game.net.players:
		var state: PlayerState = game.state_of(player)
		if state == null or not _may_touch(item, player):
			continue
		var feet: Vector3 = game.world_place(state)
		var chest: Vector3 = feet + Vector3.UP * Gunnery.CHEST
		var ready: bool = _time < _hands_out.get(player, -INF) + Tuning.number("throwing.catch_seconds") and not game.guns._is_busy(state)
		if ready and Geometry3D.get_closest_point_to_segment(chest, from, item.flight.position).distance_to(chest) <= Tuning.number("throwing.catch_reach"):
			if game.items.give(player, item.stack):
				_catch.rpc(item.number, player, item.flight.position)
				return
		var closest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
				from, item.flight.position, feet + Vector3.UP * Gunnery.GIRTH, feet + Vector3.UP * (PlayerMotor.HEIGHT - Gunnery.GIRTH))
		if closest[0].distance_to(closest[1]) <= Gunnery.GIRTH:
			var push: float = Tuning.number("throwing.bonk_push") + Tuning.number("throwing.bonk_push_per_weight") * item.stack.weight()
			game.guns._throw(player, (item.flight.velocity - _carried(state, feet)).normalized() * push)
			_bonk.rpc(item.number, player, closest[0])
			game.items.land(item.stack, closest[0], true)
			return


func _may_touch(item: ThrownItem, player: int) -> bool:
	return player != item.thrower or item.flight.age > LEAVES_HAND


## How fast someone goes because of the ship they stand on.
func _carried(state: PlayerState, at: Vector3) -> Vector3:
	var ship: Ship = game.ships.get(state.ship_id)
	return ship.velocity_at(at) if ship != null else Vector3.ZERO


# --- On every PC ---

@rpc("authority", "call_local", "reliable")
func _throw(number: int, player: int, data: Array, from: Vector3, velocity: Vector3, time: float) -> void:
	var stack: ItemStack = ItemStack.from_data(data)
	if stack == null:
		return
	var item: ThrownItem = ThrownItem.new(number, player, stack, from, velocity)
	flying[number] = item
	add_child(item)
	if player == game.net.my_id() and game.player != null:
		game.player.face(velocity)
	thrown.emit(player, item)
	# It left a moment ago on the host, and must arrive here at about the same time.
	for i: int in floori(clampf(game.clock.now() - time, 0.0, 0.3) / Pellet.STEP):
		_fly(item, Pellet.STEP)


@rpc("authority", "call_local", "reliable")
func _reach(player: int) -> void:
	reached_out.emit(player)


@rpc("authority", "call_local", "reliable")
func _catch(number: int, player: int, at: Vector3) -> void:
	_forget(number)
	caught.emit(player, at)


@rpc("authority", "call_local", "reliable")
func _bonk(number: int, player: int, at: Vector3) -> void:
	_forget(number)
	bonked.emit(player, at)


@rpc("authority", "call_local", "reliable")
func _land(number: int) -> void:
	_forget(number)


func _physics_process(delta: float) -> void:
	_time += delta
	for item: ThrownItem in flying.values():
		_fly(item, delta)


## Elsewhere it waits where it stopped until the host says what became of it.
func _fly(item: ThrownItem, delta: float) -> void:
	var from: Vector3 = item.flight.position
	var hit: Array[Impact] = [null]
	item.flight.step(delta, func(a: Vector3, b: Vector3) -> Impact:
		hit[0] = game.guns.trace(a, b)
		return hit[0])
	# A swimmer may let go of it under water, where there's no surface left to hit.
	if item.flight.velocity.y < 0.0 and item.flight.position.y < game.guns._sea(item.flight.position) - 0.1:
		item.flight.stop()
	if not game.net.is_host():
		return
	_meet_people(item, from)
	if not flying.has(item.number) or item.flight.end == Pellet.End.FLYING:
		return
	_land.rpc(item.number)
	game.items.land(item.stack, item.flight.position + (hit[0].normal * 0.3 if hit[0] != null else Vector3.ZERO))


func _forget(number: int) -> void:
	if flying.has(number):
		flying[number].queue_free()
		flying.erase(number)
