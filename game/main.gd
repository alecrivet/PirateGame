extends Node
## Entry point: opens the menu, starts games, and passes on the mouse and keys.
##   --host [--port=N]        start hosting straight away
##   --join=ADDRESS:PORT      join straight away
##   --name=X                 player name
##   --spawn=sloop            start aboard instead of on the dock
##   --hour=H                 stop the sky at this hour, 0 to 24
##   --quit-after=SECONDS     close by itself
##   --report=PATH            write what happened as JSON when closing

var _game: Game = Game.new()
var _menu: TrialMenu
var _left_reason: String = ""


func _ready() -> void:
	get_tree().auto_accept_quit = false
	_game.start_aboard = Options.text("spawn") == "sloop"
	add_child(_game)
	var sky: DayNight = DayNight.new()
	sky.clock = _game.clock
	sky.fixed_hour = Options.number("hour", -1.0)
	add_child(sky)
	add_child(PlainSea.new())
	var hud: Hud = Hud.new()
	hud.game = _game
	add_child(hud)
	_game.net.left.connect(_on_left)
	_game.started.connect(func() -> void:
		_menu.hide()
		if not Options.has("shot"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	_menu = TrialMenu.new()
	_menu.net = _game.net
	_menu.clock = _game.clock
	add_child(_menu)
	if Options.has("shot"):
		add_child(ScreenshotTaker.new())
	if Options.has("quit-after"):
		get_tree().create_timer(Options.number("quit-after")).timeout.connect(_quit)
	var player_name: String = Options.text("name", "Pirate")
	if Options.has("host"):
		_game.net.host(Transport.direct_host(int(Options.number("port", Session.DEFAULT_PORT))), player_name)
	elif Options.has("join"):
		var target: String = Options.text("join")
		_game.net.join(Transport.direct_client(target.get_slice(":", 0), target.get_slice(":", 1).to_int()), player_name)


func _on_left(reason: String) -> void:
	_left_reason = reason
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu.show()


func _unhandled_input(event: InputEvent) -> void:
	if _game.player == null:
		return
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and captured:
		_game.player.camera.turn((event as InputEventMouseMotion).relative)
	elif event is InputEventMouseButton and event.is_pressed():
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_game.player.camera.zoom(-0.5)
			MOUSE_BUTTON_WHEEL_DOWN:
				_game.player.camera.zoom(0.5)
			MOUSE_BUTTON_LEFT:
				if not _menu.visible:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		match (event as InputEventKey).physical_keycode:
			KEY_E:
				if captured:
					_game.use()
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if captured else Input.MOUSE_MODE_CAPTURED
				_menu.visible = captured


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


func _quit() -> void:
	if Options.has("report"):
		var names: Array = _game.net.players.values().map(func(p: PlayerInfo) -> String: return p.name)
		var report: Dictionary = {"players": names, "left": _left_reason}
		var file: FileAccess = FileAccess.open(Options.text("report"), FileAccess.WRITE)
		file.store_string(JSON.stringify(report, "\t"))
		file.close()
	_game.net.leave()
	get_tree().quit()
