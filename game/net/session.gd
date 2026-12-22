class_name Session
extends Node
## Who is in the game. Handles joining, refusing, leaving and lost connections.
## Works the same over any MultiplayerPeer. The host is always player 1.

signal joined()
signal left(reason: String)
signal player_added(id: int)
signal player_removed(id: int)

const DEFAULT_PORT: int = 27777
const MAX_PLAYERS: int = 10
const MAX_NAME_LENGTH: int = 20
const BEAT_SECONDS: float = 0.5
const SILENCE_LIMIT: float = 5.0
const JOIN_LIMIT: float = 5.0

var players: Dictionary[int, PlayerInfo] = {}
## What a game must share to play in this one, and the name of this build. Replaced only by tests.
var protocol: String = ""
var build: String = Protocol.build()
## The host's build, once it has let us in, or turned us away for not matching it. After a refusal it
## means: update to this build, and join again.
var host_build: String = ""
## What is switched on. The host's apply to everyone.
var features: Features = Features.new()
## Stops all sending, as if this PC had crashed. Used only by tests.
var muted: bool = false

var _active: bool = false
var _hosting: bool = false
var _joining: bool = false
var _refusal: String = ""
var _name: String = ""
## Accepted players whose connection is still finishing.
var _expected: Dictionary[int, PlayerInfo] = {}
var _heard: Dictionary[int, float] = {}
var _time: float = 0.0
var _next_beat: float = 0.0


func _ready() -> void:
	var api: SceneMultiplayer = _api()
	api.auth_timeout = JOIN_LIMIT
	api.peer_authenticating.connect(_on_authenticating)
	# Gone before the connection was finished, so peer_disconnected never comes.
	api.peer_authentication_failed.connect(func(id: int) -> void: _expected.erase(id))
	api.peer_connected.connect(_on_peer_connected)
	api.peer_disconnected.connect(_on_peer_disconnected)
	api.connection_failed.connect(func() -> void: _end("Couldn't reach the host."))
	api.server_disconnected.connect(func() -> void: _end("The host closed the game."))


func host(peer: MultiplayerPeer, player_name: String) -> void:
	if peer == null:
		_active = true
		_end("Couldn't start hosting. Another copy of the game may already be hosting on this PC.")
		return
	_start(peer, player_name, true)
	_add(_new_player(1, player_name))
	joined.emit()


func join(peer: MultiplayerPeer, player_name: String) -> void:
	if peer == null:
		_active = true
		_end("Couldn't reach the host.")
		return
	_start(peer, player_name, false)
	_joining = true


func leave(reason: String = "") -> void:
	_end(reason)


func is_active() -> bool:
	return _active


func is_host() -> bool:
	return _active and _hosting


func my_id() -> int:
	return multiplayer.get_unique_id() if _active else 0


func _process(delta: float) -> void:
	if not _active:
		return
	_time += delta
	if _joining:
		if _time > JOIN_LIMIT:
			_end("Couldn't reach the host.")
		return
	if _time >= _next_beat and not muted:
		_next_beat = _time + BEAT_SECONDS
		_beat.rpc()
	for id: int in _heard.keys():
		if _time - _heard[id] > SILENCE_LIMIT:
			_heard.erase(id)
			if not _hosting:
				_end("Lost the connection to the host.")
				return
			multiplayer.multiplayer_peer.disconnect_peer(id, true)
			_remove(id)


func _start(peer: MultiplayerPeer, player_name: String, hosting: bool) -> void:
	_end("")
	if protocol == "":
		protocol = Protocol.fingerprint()
	host_build = ""
	_name = player_name
	_hosting = hosting
	_refusal = ""
	_time = 0.0
	_next_beat = 0.0
	_active = true
	_api().auth_callback = _on_greeting if hosting else _on_answer
	multiplayer.multiplayer_peer = peer


func _end(reason: String) -> void:
	if not _active:
		return
	_active = false
	_joining = false
	_hosting = false
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_expected.clear()
	_heard.clear()
	# What was switched during a game doesn't outlast it.
	features = Features.new()
	for id: int in players.keys():
		_remove(id)
	left.emit(reason)


# --- Joining: the client greets, the host answers with a welcome or a reason ---

func _on_authenticating(id: int) -> void:
	Transport.drop_nothing(multiplayer.multiplayer_peer, id)
	if not _hosting:
		# Games from before protocols call their build "version", and tell it to people from there.
		_send(id, {"version": build, "protocol": protocol, "name": _name})


func _on_greeting(id: int, bytes: PackedByteArray) -> void:
	var greeting: Dictionary = _read(bytes)
	if not greeting.get("version") is String or not greeting.get("name") is String \
			or not greeting.get("protocol", "") is String:
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	if greeting.get("protocol", "") != protocol:
		_send(id, {"refused": _mismatch(greeting["version"].left(Protocol.LONGEST_BUILD)), "build": build})
	elif players.size() + _expected.size() >= MAX_PLAYERS:
		_send(id, {"refused": "This game is full (%d players)." % MAX_PLAYERS})
	else:
		_expected[id] = _new_player(id, greeting["name"])
		_send(id, {"welcome": true, "features": features.to_data(), "build": build})
		_api().complete_auth(id)


func _on_answer(id: int, bytes: PackedByteArray) -> void:
	var answer: Dictionary = _read(bytes)
	if answer.get("build") is String:
		host_build = answer["build"].left(Protocol.LONGEST_BUILD)
	if answer.get("refused") is String:
		# Ending here would close the connection while it is still being read.
		_end.call_deferred(answer["refused"])
	elif not features.adopt(answer.get("features")):
		_end.call_deferred("The host's game has different features. Update to join.")
	else:
		_api().complete_auth(id)


func _on_peer_connected(id: int) -> void:
	_heard[id] = _time
	if _hosting and _expected.has(id):
		var info: PlayerInfo = _expected[id]
		_expected.erase(id)
		_add(info)
		_share_roster()


func _on_peer_disconnected(id: int) -> void:
	_heard.erase(id)
	_expected.erase(id)
	if _hosting:
		_remove(id)


## What to tell someone whose game doesn't match this one.
func _mismatch(theirs: String) -> String:
	if theirs == build:
		return "Your game and the host's don't match, though both say build %s. Update to join." % build
	return "Your game is build %s and the host has %s. Update to join." % [theirs, build]


# --- Roster ---

func _new_player(id: int, player_name: String) -> PlayerInfo:
	var info: PlayerInfo = PlayerInfo.new()
	info.id = id
	info.name = JoinForm.clean_name(player_name)
	var used: Array = (players.values() + _expected.values()).map(
			func(other: PlayerInfo) -> int: return other.color_index)
	while info.color_index in used:
		info.color_index += 1
	return info


func _add(info: PlayerInfo) -> void:
	players[info.id] = info
	player_added.emit(info.id)


func _remove(id: int) -> void:
	if players.erase(id):
		player_removed.emit(id)
		if _hosting:
			_share_roster()


func _share_roster() -> void:
	_receive_roster.rpc(players.values().map(func(p: PlayerInfo) -> Dictionary: return p.to_data()))


@rpc("authority", "call_remote", "reliable")
func _receive_roster(entries: Array) -> void:
	var present: Dictionary[int, bool] = {}
	for entry: Dictionary in entries:
		var info: PlayerInfo = PlayerInfo.from_data(entry)
		present[info.id] = true
		if not players.has(info.id):
			_add(info)
	for id: int in players.keys():
		if not present.has(id):
			_remove(id)
	if _joining:
		_joining = false
		joined.emit()


@rpc("any_peer", "call_remote", "unreliable")
func _beat() -> void:
	_heard[multiplayer.get_remote_sender_id()] = _time


# --- Helpers ---

func _api() -> SceneMultiplayer:
	return multiplayer as SceneMultiplayer


func _send(id: int, message: Dictionary) -> void:
	_api().send_auth(id, JSON.stringify(message).to_utf8_buffer())


func _read(bytes: PackedByteArray) -> Dictionary:
	var json: JSON = JSON.new()
	if json.parse(bytes.get_string_from_utf8()) == OK and json.data is Dictionary:
		return json.data
	return {}
