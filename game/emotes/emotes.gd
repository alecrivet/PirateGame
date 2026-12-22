class_name Emotes
extends Node
## Who is waving, dancing or lying about. What happens once is an event. What goes on is state, which
## the host keeps, so people who join later see it too. Moving always stops it.

## Slower than this counts as standing still.
const STILL: float = 0.2

class Act:
	extends RefCounted
	var kind: EmoteKind
	var time: float = 0.0

var game: Game

## What goes on until they move. Players doing nothing aren't in it.
var _staying: Dictionary[int, StringName] = {}
var _once: Dictionary[int, Act] = {}


func _init(owner_game: Game) -> void:
	name = "Emotes"
	game = owner_game
	game.net.player_added.connect(_on_player_added)
	game.net.player_removed.connect(_forget)
	game.net.left.connect(func(_reason: String) -> void:
		_staying.clear()
		_once.clear())
	game.drawn.connect(_show)
	# Finds any mistake in the data now, not when someone first waves.
	EmoteCatalog.kinds()


## What a player is in the middle of until they move, or &"".
func staying(player: int) -> StringName:
	return _staying.get(player, &"")


## What a player is doing for a moment, or &"".
func doing(player: int) -> StringName:
	return _once[player].kind.id if _once.has(player) else &""


# --- This player ---

func can(id: StringName) -> bool:
	if game.player == null or not _may(game.player.current_state(0.0), EmoteCatalog.kind(id)):
		return false
	return not EmoteCatalog.kind(id).stays or _is_still()


func start(id: StringName) -> void:
	if can(id):
		_start.rpc_id(1, id)


func _is_still() -> bool:
	var state: PlayerState = game.player.current_state(0.0)
	return state.speed < STILL and not state.airborne


func _physics_process(delta: float) -> void:
	for player: int in _once.keys():
		_once[player].time += delta
		if _once[player].time >= _once[player].kind.seconds:
			_once.erase(player)
	if _staying.is_empty():
		return
	if game.net.is_host() and not game.net.features.on(&"emotes"):
		for player: int in _staying.keys():
			_stay.rpc(player, &"", false)
		return
	var own: int = game.net.my_id()
	if game.player != null and _staying.has(own) and not (can(_staying[own])):
		# At once here, so nobody waits for the host to be let go.
		_staying.erase(own)
		_stop.rpc_id(1)


# --- Deciding, on the host ---

## Hands are full at the wheel and on a ladder, and nobody lies down in the water.
func _may(state: PlayerState, kind: EmoteKind) -> bool:
	if kind == null or state == null or not game.net.features.on(&"emotes") or state.mode == PlayerMotor.Mode.LADDER:
		return false
	if game.ships.has(state.ship_id) and game.ships[state.ship_id].state.wheel_holder == state.id:
		return false
	return not kind.stays or state.mode != PlayerMotor.Mode.SWIM


@rpc("any_peer", "call_local", "reliable")
func _start(id: StringName) -> void:
	var asker: int = multiplayer.get_remote_sender_id()
	var kind: EmoteKind = EmoteCatalog.kind(id)
	if not game.net.is_host() or not _may(game.state_of(asker), kind):
		return
	if kind.stays:
		_stay.rpc(asker, id, true)
	elif not _once.has(asker):
		_do_once.rpc(asker, id)


@rpc("any_peer", "call_local", "reliable")
func _stop() -> void:
	if game.net.is_host():
		_stay.rpc(multiplayer.get_remote_sender_id(), &"", false)


# --- On every PC ---

## Someone who only just joined gets it without the sound.
@rpc("authority", "call_local", "reliable")
func _stay(player: int, id: StringName, just_now: bool) -> void:
	if id == &"":
		_staying.erase(player)
		return
	_staying[player] = id
	if just_now:
		Voice.say(game.visual_of(player), EmoteCatalog.kind(id).sound)


@rpc("authority", "call_local", "reliable")
func _do_once(player: int, id: StringName) -> void:
	var act: Act = Act.new()
	act.kind = EmoteCatalog.kind(id)
	_once[player] = act
	Voice.say(game.visual_of(player), act.kind.sound)


func _on_player_added(id: int) -> void:
	if game.net.is_host() and id != 1:
		for player: int in _staying:
			_stay.rpc_id(id, player, _staying[player], false)


func _forget(player: int) -> void:
	_staying.erase(player)
	_once.erase(player)


# --- Drawing ---

func _show() -> void:
	for player: int in game.net.players:
		var visual: PirateVisual = game.visual_of(player)
		if visual != null:
			visual.pose = _pose_of(player, visual)


## Someone sitting can still wave, and someone waving can still point.
func _pose_of(player: int, visual: PirateVisual) -> Dictionary[StringName, Vector3]:
	var pose: Dictionary[StringName, Vector3] = {}
	if game.net.features.on(&"emotes"):
		if _staying.has(player):
			# By the shared clock, so everyone who dances is in step.
			pose.merge(EmoteCatalog.kind(_staying[player]).pose_at(game.clock.render_time()))
		if _once.has(player):
			pose.merge(_once[player].kind.pose_at(_once[player].time), true)
	pose.merge(game.pointing.pose_of(player, visual), true)
	return pose
