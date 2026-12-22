class_name Game
extends Node3D
## One running game: the people, the land, the ships, and the messages that keep every PC in step.
## The host decides everything except how each player moves, which their own PC decides.

signal started()
## Everything is in place for this frame's picture. Measure positions here, not in between.
signal drawn()

const SEND_SECONDS: float = 0.05
const SLOOP: int = 1

var net: Session = Session.new()
var clock: NetClock = NetClock.new()
var ground: Ground
var ships: Dictionary[int, Ship] = {}
var controls: Dictionary[int, ShipControl] = {}
var remotes: Dictionary[int, RemotePlayer] = {}
var items: ItemWorld
var hands: Hands
var throwing: Throwing
var guns: Gunnery
var conditions: ConditionWorld
var digging: DigWorld
var chat: CrewChat
var rescue: Rescue
var emotes: Emotes
var pointing: Pointing
## Shows this player where things are.
var markers: Markers
var decks: Decks
## What the host changes during play.
var rules: LiveRules
var creatures: CreatureWorld
## This PC's player, or null until they've arrived.
var player: Player = null
## Where this player starts: on the sloop, or on the dock.
var start_aboard: bool = false
## What the use key would do now.
var interaction: Interaction = Interaction.new()

var _since_send: float = 0.0
var _steps: StepClock = StepClock.new()


func _init(land: Ground = null) -> void:
	ground = land if land != null else FlatGround.new()
	# Messages find their way by name, so it must be the same on every PC.
	name = "Game"
	net.name = "Net"
	clock.name = "Clock"
	clock.net = net
	add_child(net)
	add_child(clock)
	add_child(ground)
	net.joined.connect(_on_joined)
	net.left.connect(_on_left)
	net.player_added.connect(_on_player_added)
	net.player_removed.connect(_on_player_removed)
	items = ItemWorld.new(self)
	add_child(items)
	hands = Hands.new(self)
	add_child(hands)
	# Before the guns, which note where ships were once everything has flown past them.
	throwing = Throwing.new(self)
	add_child(throwing)
	guns = Gunnery.new(self)
	add_child(guns)
	var gun_show: GunShow = GunShow.new(self)
	add_child(gun_show)
	add_child(ThrowShow.new(self, gun_show))
	conditions = ConditionWorld.new(self)
	add_child(conditions)
	digging = DigWorld.new(self)
	add_child(digging)
	chat = CrewChat.new(self)
	add_child(chat)
	decks = Decks.new(self)
	add_child(decks)
	add_child(PlayerEffects.new(self))
	add_child(PropEffects.new(self))
	markers = Markers.new(self)
	add_child(markers)
	pointing = Pointing.new(self)
	add_child(pointing)
	emotes = Emotes.new(self)
	add_child(emotes)
	add_child(DebugTable.new(self))
	rescue = Rescue.new(self)
	add_child(rescue)
	rules = LiveRules.new(self)
	add_child(rules)
	creatures = CreatureWorld.new(self)
	add_child(creatures)


func use() -> void:
	if player == null:
		return
	match interaction.kind:
		&"ladder":
			player.motor.climb(interaction.ship)
		&"bell":
			_ask(_ring_bell)
		&"wheel", &"sail", &"anchor":
			_ask(_use_ship.bind(interaction.ship.state.id, interaction.kind))
		&"catch":
			throwing.reach_out()
		&"item":
			items.pick_up(interaction.target)
		&"hold":
			items.hold_opened.emit(interaction.ship.state.id)
		&"help":
			rescue.help_up(interaction.target)


## A player's feet in the world.
func world_place(state: PlayerState) -> Vector3:
	var ship: Ship = ships.get(state.ship_id)
	return ship.pose() * state.position if ship != null else state.position


func visual_of(id: int) -> PirateVisual:
	if id == net.my_id():
		return player.visual if player != null else null
	return remotes[id].visual if remotes.has(id) else null


## The people and ships that can be pointed at. The ship you're on is all around you, so it isn't one.
func sights(_from: Vector3, _way: Vector3) -> Array[Sight]:
	var found: Array[Sight] = []
	for id: int in remotes:
		if remotes[id].latest != null:
			found.append(Sight.new(net.players[id].name, remotes[id].position + Vector3.UP * PlayerMotor.HEIGHT / 2.0,
					PlayerMotor.HEIGHT / 2.0, ships.get(remotes[id].latest.ship_id)))
	for ship: Ship in ships.values():
		if ship != player.motor.ship:
			found.append(Sight.new(ship.layout.title, ship.pose() * (Vector3.UP * ship.layout.deck_height), ship.layout.width, ship))
	return found


## The ship that this spot in the world is on or right above, or null.
func ship_at(place: Vector3) -> Ship:
	for ship: Ship in ships.values():
		var local: Vector3 = ship.pose().affine_inverse() * place
		if local.y > 0.0 and local.y < PlayerMotor.NEARBY and ship.outside_distance(local) == 0.0:
			return ship
	return null


func return_to_dock() -> void:
	if player != null:
		player.place(ground.dock_spawn())


func _physics_process(delta: float) -> void:
	ground.show_island_props(net.features.on(&"props"))
	if not net.is_active():
		return
	# On the host this is simply now.
	var time: float = _steps.advance(delta, clock.arrival_time())
	if net.is_host():
		_run_ships(delta, time)
	_place_ships()
	if player == null:
		_try_to_start()
		return
	ground.set_anchors(_places())
	player.motor.pace = items.pace() * conditions.stat(&"walk")
	player.motor.spring = conditions.stat(&"jump")
	player.stagger = conditions.stat(&"stagger")
	player.aiming = guns.own_gun() != null or pointing.looking
	var place: Vector3 = player.motor.world_position()
	player.motor.swim_pace = ground.sea.swim_pace(Vector2(place.x, place.z)) * conditions.stat(&"swim")
	var asked: MoveInput = player.step(delta)
	interaction = rescue.choose(throwing.choose(items.choose(Interaction.find(player, ships, ground))))
	_since_send += delta
	if _since_send >= SEND_SECONDS:
		_since_send = fmod(_since_send, SEND_SECONDS)
		_send(asked, time)


func _process(delta: float) -> void:
	if not net.is_active():
		return
	_place_ships()
	if player != null:
		player.draw(delta)
	var time: float = clock.others_time()
	for remote: RemotePlayer in remotes.values():
		remote.draw(time, delta)
	drawn.emit()


## What a player last said about themselves, or null if they haven't arrived yet.
func state_of(id: int) -> PlayerState:
	if id == net.my_id():
		return player.current_state(0.0) if player != null else null
	return remotes[id].latest if remotes.has(id) else null


# --- Ships ---

func _run_ships(delta: float, time: float) -> void:
	for id: int in ships:
		var ship: Ship = ships[id]
		controls[id].tick(delta, _aboard(id))
		ship.simulate(delta, time, ground.is_blocked.bind(ship.layout.draft), ground.sea.ship_pace(ship.state.position))


func _place_ships() -> void:
	var time: float = clock.render_time()
	for ship: Ship in ships.values():
		ship.update_pose(time)


func _aboard(ship_id: int) -> Dictionary[int, Vector3]:
	var found: Dictionary[int, Vector3] = {}
	if player != null and player.motor.ship != null and player.motor.ship.state.id == ship_id:
		found[player.id] = player.motor.deck_position()
	for id: int in remotes:
		var latest: PlayerState = remotes[id].latest
		if latest != null and latest.ship_id == ship_id:
			found[id] = latest.position
	return found


func _add_ship(id: int) -> Ship:
	var ship: Ship = Ship.new()
	ship.name = "Ship%d" % id
	ship.setup(id, ShipLayout.load_file("res://ships/sloop_layout.json"))
	add_child(ship)
	ships[id] = ship
	return ship


## Everywhere land must be loaded: the host needs all players and ships, others only themselves.
func _places() -> Array[Vector3]:
	var places: Array[Vector3] = [player.motor.world_position()]
	if net.is_host():
		for ship: Ship in ships.values():
			places.append(ship.pose().origin)
		for remote: RemotePlayer in remotes.values():
			if remote.latest != null:
				places.append(remote.position)
	return places


# --- Arriving and leaving ---

func _on_joined() -> void:
	if net.is_host():
		var sloop: Ship = _add_ship(SLOOP)
		sloop.state.position = ground.berth_position(5.0)
		sloop.state.heading = ground.berth_heading()
		sloop.state.anchored = true
		controls[SLOOP] = ShipControl.new(sloop.state, sloop.layout)


## A newcomer waits until they know the time and where the ship is.
func _try_to_start() -> void:
	if net.players.is_empty() or not clock.is_ready() or not ships.has(SLOOP):
		return
	player = Player.new()
	player.id = net.my_id()
	player.ground = ground
	player.motor.ships = ships
	player.motor.water_height = func(at: Vector3) -> float:
		return WaveField.height(Vector2(at.x, at.z), clock.render_time())
	add_child(player)
	player.motor.landed.connect(rescue.fell)
	player.visual.set_color_index(net.players[player.id].color_index)
	if start_aboard:
		player.board(ships[SLOOP], ships[SLOOP].layout.points[&"spawn"])
	else:
		player.place(ground.dock_spawn())
	player.camera.make_current()
	started.emit()


func _on_left(_reason: String) -> void:
	if player != null:
		player.queue_free()
		player = null
	for ship: Ship in ships.values():
		ship.queue_free()
	ships.clear()
	controls.clear()
	interaction = Interaction.new()


func _on_player_added(id: int) -> void:
	if id == net.my_id():
		return
	var remote: RemotePlayer = RemotePlayer.new()
	remote.ships = ships
	remote.setup(net.players[id])
	add_child(remote)
	remotes[id] = remote


func _on_player_removed(id: int) -> void:
	if remotes.has(id):
		remotes[id].queue_free()
		remotes.erase(id)


# --- Messages ---

func _send(asked: MoveInput, time: float) -> void:
	var own: PlayerState = player.current_state(time)
	if player.is_steering():
		_ask(_steer.bind(player.motor.ship.state.id, asked.direction.x))
	if not net.is_host():
		_receive_player.rpc_id(1, StateCodec.pack([own], []))
		return
	var players: Array[PlayerState] = [own]
	for remote: RemotePlayer in remotes.values():
		if remote.latest != null:
			players.append(remote.latest)
	var states: Array[ShipState] = []
	for ship: Ship in ships.values():
		states.append(ship.state)
	if multiplayer.get_peers().size() > 0:
		_receive_world.rpc(StateCodec.pack(players, states))


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _receive_player(bytes: PackedByteArray) -> void:
	var update: WorldState = StateCodec.unpack(bytes)
	var sender: int = multiplayer.get_remote_sender_id()
	# Nobody may move someone else.
	if update != null and update.players.size() == 1 and update.players[0].id == sender and remotes.has(sender):
		remotes[sender].push(update.players[0])


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _receive_world(bytes: PackedByteArray) -> void:
	var update: WorldState = StateCodec.unpack(bytes)
	if update == null:
		return
	for state: ShipState in update.ships:
		var ship: Ship = ships.get(state.id)
		if ship == null:
			ship = _add_ship(state.id)
		ship.receive(state)
	for state: PlayerState in update.players:
		if remotes.has(state.id):
			remotes[state.id].push(state)


## Runs a request on the host, wherever this is called.
func _ask(request: Callable) -> void:
	request.rpc_id(1)


@rpc("any_peer", "call_local", "unreliable_ordered", 2)
func _steer(ship_id: int, amount: float) -> void:
	if net.is_host() and controls.has(ship_id) and conditions.able(_asker()):
		controls[ship_id].steer(_asker(), amount)


@rpc("any_peer", "call_local", "reliable")
func _use_ship(ship_id: int, point: StringName) -> void:
	if net.is_host() and controls.has(ship_id) and conditions.able(_asker()):
		controls[ship_id].use(_asker(), point)


@rpc("any_peer", "call_local", "reliable")
func _ring_bell() -> void:
	if net.is_host() and conditions.able(_asker()):
		controls[SLOOP].recall(ground.berth_position(5.0), ground.berth_heading())


func _asker() -> int:
	return multiplayer.get_remote_sender_id()
