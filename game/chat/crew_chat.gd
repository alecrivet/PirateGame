class_name CrewChat
extends Node
## The host decides who heard each line. Only crew-wide speech enters the log.

signal received(id: int, speaker: String, text: String, nearby: bool, replay: bool)

class Line:
	var id: int
	var speaker: String
	var text: String

var _game: Game
var _rules: ChatRules = ChatRules.new()
var _history: Array[Line] = []


func _init(game: Game) -> void:
	name = "CrewChat"
	var issue: String = ChatRules.configuration_problem()
	if issue != "":
		printerr("Chat: ", issue)
		(Engine.get_main_loop() as SceneTree).quit(1)
		return
	_game = game
	game.net.player_added.connect(_catch_up)
	game.net.player_removed.connect(_rules.forget)
	game.net.left.connect(func(_reason: String) -> void: _history.clear())


func say(text: String, nearby: bool = false) -> void:
	if _game.net.players.has(_game.net.my_id()):
		_request.rpc_id(get_multiplayer_authority(), text, nearby)


@rpc("any_peer", "call_local", "reliable")
func _request(text: String, nearby: bool) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if not _game.net.is_host() or not _game.net.players.has(id):
		return
	var slur: float = _game.conditions.of(id).stat(&"slur")
	var accepted: String = _rules.accept(id, _game.clock.now(), text, slur)
	if accepted.is_empty():
		return
	var speaker: String = _game.net.players[id].name
	if nearby:
		var state: PlayerState = _game.state_of(id)
		if state == null:
			return
		var origin: Vector3 = _game.world_place(state)
		for listener: int in _game.net.players:
			var other: PlayerState = _game.state_of(listener)
			if other != null and origin.distance_to(_game.world_place(other)) <= Tuning.number("chat.range"):
				_deliver.rpc_id(listener, id, speaker, accepted, true, false)
		return

	var line: Line = Line.new()
	line.id = id
	line.speaker = speaker
	line.text = accepted
	_history.append(line)
	while _history.size() > int(Tuning.number("chat.history")):
		_history.pop_front()
	_deliver.rpc(id, speaker, accepted, false, false)


func _catch_up(listener: int) -> void:
	if not _game.net.is_host() or listener == _game.net.my_id():
		return
	# One reliable packet per line keeps even full-length Unicode messages small.
	for line: Line in _history:
		_deliver.rpc_id(listener, line.id, line.speaker, line.text, false, true)


@rpc("authority", "call_local", "reliable")
func _deliver(id: int, speaker: String, text: String, nearby: bool, replay: bool) -> void:
	received.emit(id, speaker, text, nearby, replay)
