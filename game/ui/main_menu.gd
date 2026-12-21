class_name MainMenu
extends CanvasLayer
## The first screen: who you are, where you start, and whether to host or join.
## It also says why the last game ended.

signal quit_asked()

const HOME: StringName = &"home"
const HOST: StringName = &"host"
const JOIN: StringName = &"join"
const SETTINGS: StringName = &"settings"
## Up by itself whenever a connection is being made.
const WAITING: StringName = &"waiting"
const NOT_LOOKING: int = IP.RESOLVER_INVALID_ID

var game: Game
var page: StringName = HOME

var _pages: Dictionary[StringName, Control] = {}
var _trouble: Label = Look.label("", Look.TROUBLE)
var _name_box: LineEdit = LineEdit.new()
var _target_box: LineEdit = LineEdit.new()
var _on_dock: Button = Button.new()
var _aboard: Button = Button.new()
## Where to go back to if connecting fails. Once in a game, that's the first page.
var _came_from: StringName = HOME
## Looking up a PC's name can take seconds, so it happens in the background.
var _lookup: int = NOT_LOOKING
var _port: int = 0


func _ready() -> void:
	# In front of the prompts and the hotbar.
	layer = 10
	var screen: Control = Control.new()
	screen.theme = Look.theme()
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(screen)
	var column: VBoxContainer = Look.column()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 56)
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	screen.add_child(column)
	column.add_child(BlockTitle.new(ProjectSettings.get_setting("application/config/name"), 4.0))
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size.x = 430.0
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(panel)
	var inside: VBoxContainer = Look.column()
	panel.add_child(inside)
	inside.add_child(_trouble)
	_pages = {HOME: _home_page(), HOST: _host_page(), JOIN: _join_page(), SETTINGS: SettingsPage.new(), WAITING: _waiting_page()}
	(_pages[SETTINGS] as SettingsPage).closed.connect(open.bind(HOME))
	for made: Control in _pages.values():
		inside.add_child(made)
	game.started.connect(func() -> void:
		_came_from = HOME
		hide())
	game.net.left.connect(func(reason: String) -> void: open(_came_from, reason))
	open(HOME)


## Shows a page, with what went wrong if anything did.
func open(next: StringName, trouble: String = "") -> void:
	page = next
	for id: StringName in _pages:
		_pages[id].visible = id == page
	_trouble.text = trouble
	_trouble.visible = trouble != ""
	show()
	_focus_first(_pages[page])


func has_page(title: StringName) -> bool:
	return _pages.has(title)


func _process(_delta: float) -> void:
	if not visible:
		return
	if _lookup != NOT_LOOKING:
		_check_lookup()
	elif game.net.is_active() and page != WAITING:
		open(WAITING)


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		if page == WAITING:
			_cancel()
		else:
			open(HOME)
		get_viewport().set_input_as_handled()


# --- Pages ---

func _home_page() -> Control:
	var made: VBoxContainer = Look.column()
	made.add_child(Look.label("Your name"))
	_name_box.text = Settings.recall(&"name")
	_name_box.placeholder_text = JoinForm.DEFAULT_NAME
	_name_box.max_length = Session.MAX_NAME_LENGTH
	made.add_child(_name_box)
	made.add_child(Look.label("Where you start"))
	var places: HBoxContainer = HBoxContainer.new()
	var group: ButtonGroup = ButtonGroup.new()
	_on_dock.text = "On the dock"
	_aboard.text = "Aboard the sloop"
	for place: Button in [_on_dock, _aboard]:
		place.toggle_mode = true
		place.button_group = group
		place.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		places.add_child(place)
	var aboard: bool = game.start_aboard or Settings.recall(&"start") == "aboard"
	_aboard.button_pressed = aboard
	_on_dock.button_pressed = not aboard
	made.add_child(places)
	made.add_child(HSeparator.new())
	made.add_child(Look.button("Host a game", open.bind(HOST)))
	made.add_child(Look.button("Join a friend", open.bind(JOIN)))
	made.add_child(Look.button("Settings", open.bind(SETTINGS)))
	made.add_child(Look.button("Quit", func() -> void: quit_asked.emit()))
	return made


func _host_page() -> Control:
	var made: VBoxContainer = Look.column()
	made.add_child(Look.label("Host a game", Look.HEADING))
	made.add_child(Look.button("Host through Steam", _host_steam))
	made.add_child(Look.label("Easiest. Once you're in, press Esc to copy your Steam ID and send it to your friends.", Look.SMALL))
	made.add_child(Look.button("Host by address", _host_direct))
	made.add_child(Look.label("For friends on your own network, or on one you share, such as Tailscale.", Look.SMALL))
	made.add_child(Look.button("Back", open.bind(HOME)))
	return made


func _join_page() -> Control:
	var made: VBoxContainer = Look.column()
	made.add_child(Look.label("Join a friend", Look.HEADING))
	made.add_child(Look.label("Paste the host's Steam ID or address"))
	_target_box.text = Settings.recall(&"address")
	_target_box.placeholder_text = "Like 100.64.0.5"
	_target_box.text_submitted.connect(func(_text: String) -> void: _join())
	made.add_child(_target_box)
	made.add_child(Look.button("Join", _join))
	made.add_child(Look.button("Back", open.bind(HOME)))
	return made


func _waiting_page() -> Control:
	var made: VBoxContainer = Look.column()
	made.add_child(Look.label("Rowing over...", Look.HEADING))
	made.add_child(Look.button("Cancel", _cancel))
	return made


func _focus_first(inside: Control) -> void:
	for control: Control in inside.find_children("*", "Control", true, false):
		if (control is Button or control is LineEdit) and control.is_visible_in_tree():
			control.grab_focus()
			return


# --- Hosting and joining ---

func _host_steam() -> void:
	var problem: String = Transport.steam_start()
	if problem != "":
		open(HOST, problem)
		return
	_set_off()
	game.net.host(Transport.steam_host(), JoinForm.clean_name(_name_box.text))


func _host_direct() -> void:
	_set_off()
	game.net.host(Transport.direct_host(int(Options.number("port", Session.DEFAULT_PORT))), JoinForm.clean_name(_name_box.text))


func _join() -> void:
	var target: JoinTarget = JoinForm.parse_target(_target_box.text)
	var problem: String = target.error
	if target.kind == &"steam":
		problem = Transport.steam_start()
	if problem != "":
		open(JOIN, problem)
		return
	Settings.remember(&"address", _target_box.text.strip_edges())
	_set_off()
	if target.kind == &"steam":
		game.net.join(Transport.steam_client(target.steam_id), JoinForm.clean_name(_name_box.text))
	elif target.address.is_valid_ip_address():
		game.net.join(Transport.direct_client(target.address, target.port), JoinForm.clean_name(_name_box.text))
	else:
		_port = target.port
		_lookup = IP.resolve_hostname_queue_item(target.address, IP.TYPE_IPV4)
		if _lookup == NOT_LOOKING:
			open(JOIN, "Too many addresses are being looked up. Try again in a moment.")


func _check_lookup() -> void:
	var status: IP.ResolverStatus = IP.get_resolve_item_status(_lookup)
	if status == IP.RESOLVER_STATUS_WAITING:
		return
	var address: String = IP.get_resolve_item_address(_lookup) if status == IP.RESOLVER_STATUS_DONE else ""
	_stop_lookup()
	if address == "":
		open(JOIN, "Couldn't find a PC with that name. Check the spelling, or ask the host for their Steam ID.")
	else:
		game.net.join(Transport.direct_client(address, _port), JoinForm.clean_name(_name_box.text))


## Remembers what was filled in, and waits.
func _set_off() -> void:
	Settings.remember(&"name", _name_box.text.strip_edges())
	Settings.remember(&"start", "aboard" if _aboard.button_pressed else "dock")
	game.start_aboard = _aboard.button_pressed
	var from: StringName = page
	open(WAITING)
	_came_from = from


func _cancel() -> void:
	if _lookup != NOT_LOOKING:
		_stop_lookup()
		open(_came_from)
	else:
		game.net.leave()


func _stop_lookup() -> void:
	IP.erase_resolve_item(_lookup)
	_lookup = NOT_LOOKING
