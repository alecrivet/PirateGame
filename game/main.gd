extends Node
## Entry point. Reads command-line options and opens the right screen.
##   --host [--port=N]        start hosting straight away
##   --join=ADDRESS:PORT      join straight away
##   --name=X                 player name
##   --quit-after=SECONDS     close by itself
##   --report=PATH            write what happened as JSON when closing

var _net: Session
var _clock: NetClock
var _left_reason: String = ""


func _ready() -> void:
	get_tree().auto_accept_quit = false
	_net = Session.new()
	_net.name = "Net"
	add_child(_net)
	_clock = NetClock.new()
	_clock.name = "Clock"
	_clock.net = _net
	add_child(_clock)
	var menu: TrialMenu = TrialMenu.new()
	menu.net = _net
	menu.clock = _clock
	add_child(menu)
	_net.left.connect(func(reason: String) -> void: _left_reason = reason)
	if Options.has("shot"):
		add_child(ScreenshotTaker.new())
	if Options.has("quit-after"):
		get_tree().create_timer(Options.number("quit-after")).timeout.connect(_quit)
	var player_name: String = Options.text("name", "Pirate")
	if Options.has("host"):
		_net.host(Transport.direct_host(int(Options.number("port", Session.DEFAULT_PORT))), player_name)
	elif Options.has("join"):
		var target: String = Options.text("join")
		_net.join(Transport.direct_client(target.get_slice(":", 0), target.get_slice(":", 1).to_int()), player_name)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


func _quit() -> void:
	if Options.has("report"):
		var names: Array = _net.players.values().map(func(p: PlayerInfo) -> String: return p.name)
		var report: Dictionary = {"players": names, "left": _left_reason}
		var file: FileAccess = FileAccess.open(Options.text("report"), FileAccess.WRITE)
		file.store_string(JSON.stringify(report, "\t"))
		file.close()
	_net.leave()
	get_tree().quit()
