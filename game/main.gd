extends Node
## Entry point: opens the menu, starts games, and passes on the mouse and keys.
##   --host [--port=N]        start hosting straight away
##   --join=ADDRESS:PORT      join straight away
##   --debug                  host straight away, beside a table with one of every item
##   --name=X                 player name
##   --spawn=sloop            start aboard instead of on the dock
##   --hour=H                 stop the sky at this hour, 0 to 24
##   --robot=ROLE             let a robot play: still, walk, steer, island_a or island_b
##   --quit-after=SECONDS     close by itself
##   --report=PATH            write what happened as JSON when closing
##   --linger=SECONDS         after reporting, wait this long before leaving
##   --menu=NAME              open a screen. Before a game: home, host, join, settings or waiting.
##                            In one, with --host: backpack, hold, pause, pause_settings or pause_rules

var _world: World = World.new()
var _game: Game = Game.new(_world)
var _menu: MainMenu = MainMenu.new()
var _menu_view: MenuView = MenuView.new()
var _pause: PauseMenu = PauseMenu.new()
var _chat: ChatView = ChatView.new()
var _left_reason: String = ""
var _recorder: Recorder = null
var _sea_sound: SeaSound = SeaSound.new()


func _ready() -> void:
	get_tree().auto_accept_quit = false
	# Pictures and robots must come out the same on every PC. The tests choose for themselves.
	if get_tree().current_scene == self:
		Settings.use_file("" if Options.has("shot") or Options.has("robot") else Settings.SAVED)
	_game.start_aboard = Options.text("spawn") == "sloop"
	add_child(_game)
	add_child(_sea_sound)
	var ocean: Ocean = Ocean.new()
	ocean.clock = _game.clock
	ocean.sea = _world.sea
	add_child(ocean)
	ocean.under_water.crossed.connect(_sea_sound.muffle)
	ocean.prepare(_world.dock_spawn().origin)
	var sky: DayNight = DayNight.new()
	sky.clock = _game.clock
	sky.changed.connect(ocean.light)
	ocean.under_water.tinted.connect(sky.tint)
	sky.fixed_hour = Options.number("hour", -1.0)
	add_child(sky)
	var hud: Hud = Hud.new()
	hud.game = _game
	add_child(hud)
	var arrival: ArrivalTitle = ArrivalTitle.new()
	arrival.game = _game
	add_child(arrival)
	var aim: AimView = AimView.new()
	aim.game = _game
	hud.add_child(aim)
	var marks: MarkerView = MarkerView.new()
	marks.game = _game
	hud.add_child(marks)
	var looking: PointView = PointView.new()
	looking.game = _game
	hud.add_child(looking)
	var wheel: EmoteWheel = EmoteWheel.new()
	wheel.game = _game
	add_child(wheel)
	var inventory: InventoryScreen = InventoryScreen.new()
	inventory.game = _game
	add_child(inventory)
	inventory.toggled.connect(func(now: bool) -> void: hud.quiet = now)
	var shovel: Shovel = Shovel.new()
	shovel.game = _game
	add_child(shovel)
	_game.net.left.connect(_on_left)
	_game.started.connect(func() -> void:
		if not Options.has("shot") and not Options.has("robot"):
			MouseGrab.hold())
	_menu_view.game = _game
	add_child(_menu_view)
	_menu_view.open()
	_menu.game = _game
	_menu.quit_asked.connect(_quit)
	add_child(_menu)
	_pause.game = _game
	_pause.toggled.connect(func(now: bool) -> void: hud.quiet = now)
	add_child(_pause)
	_chat.game = _game
	add_child(_chat)
	if Options.has("menu"):
		_open_screen(Options.text("menu"), inventory)
	elif Options.has("at"):
		# A picture of a place.
		_menu.hide()
	if Options.has("robot"):
		var robot: Robot = Robot.new()
		robot.game = _game
		robot.role = Options.text("robot")
		add_child(robot)
	if Options.has("report"):
		_recorder = Recorder.new()
		_recorder.game = _game
		add_child(_recorder)
	if Options.has("shot") or Options.has("robot"):
		# Nobody is listening, and it would disturb whoever is using the PC.
		AudioServer.set_bus_mute(0, true)
	if Options.has("shot"):
		add_child(ScreenshotTaker.new())
		if Options.has("at"):
			_world.watched = [Options.vector("at", Vector3.ZERO), Options.vector("look", Vector3.ZERO)]
			_world.set_anchors([])
	if Options.has("quit-after"):
		get_tree().create_timer(Options.number("quit-after")).timeout.connect(_quit)
	var player_name: String = Options.text("name", "Pirate")
	if Options.has("host") or (Options.has("debug") and not Options.has("join")):
		_game.net.host(Transport.direct_host(int(Options.number("port", Session.DEFAULT_PORT))), player_name)
	elif Options.has("join"):
		var target: String = Options.text("join")
		_game.net.join(Transport.direct_client(target.get_slice(":", 0), target.get_slice(":", 1).to_int()), player_name)


func _process(_delta: float) -> void:
	AudioServer.set_bus_volume_linear(0, Settings.number(&"volume"))


func _open_screen(title: String, inventory: InventoryScreen) -> void:
	match title:
		"backpack":
			_game.started.connect(inventory.open)
		"hold":
			_game.started.connect(func() -> void:
				_game.player.board(_game.ships[Game.SLOOP], _game.ships[Game.SLOOP].layout.points[&"hatch"])
				inventory.open(Game.SLOOP))
		"pause":
			_game.started.connect(_pause.open)
		"pause_settings":
			_game.started.connect(_pause.open_settings)
		"pause_rules":
			_game.started.connect(_pause.open_rules)
		_:
			if not _menu.has_page(title):
				printerr("There is no screen called \"%s\"" % title)
				get_tree().quit(1)
				return
			_menu.open(title)


func _on_left(reason: String) -> void:
	_left_reason = reason
	MouseGrab.release()
	_menu_view.open()


func _unhandled_input(event: InputEvent) -> void:
	if _game.player == null or _chat.typing():
		return
	var captured: bool = MouseGrab.is_held()
	if event is InputEventMouseMotion and captured:
		_game.player.camera.turn((event as InputEventMouseMotion).relative)
	elif event is InputEventMouseButton and event.is_pressed():
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_game.player.camera.zoom(-0.5)
			MOUSE_BUTTON_WHEEL_DOWN:
				_game.player.camera.zoom(0.5)
			MOUSE_BUTTON_LEFT:
				if captured:
					_game.guns.pull_trigger()
				elif not _pause.visible:
					MouseGrab.hold()
			MOUSE_BUTTON_RIGHT:
				if captured:
					_game.throwing.throw()
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		match (event as InputEventKey).physical_keycode:
			KEY_E:
				if captured:
					_game.use()
			KEY_ESCAPE:
				if _pause.visible:
					_pause.back()
				else:
					_pause.open()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


func _quit() -> void:
	if Options.has("report"):
		var report: Dictionary = _recorder.report()
		report["names"] = _game.net.players.values().map(func(p: PlayerInfo) -> String: return p.name)
		report["left"] = _left_reason
		var file: FileAccess = FileAccess.open(Options.text("report"), FileAccess.WRITE)
		file.store_string(JSON.stringify(report, "\t"))
		file.close()
		await get_tree().create_timer(Options.number("linger")).timeout
	_game.net.leave()
	# Godot reports a leak if a sound is still being mixed when it closes.
	_sea_sound.stop()
	await get_tree().create_timer(0.1).timeout
	get_tree().quit()
