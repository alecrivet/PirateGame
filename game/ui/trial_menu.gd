class_name TrialMenu
extends Control
## Bare screen for testing whether friends can connect. The real main menu replaces it.

var net: Session
var clock: NetClock

var _name_box: LineEdit = LineEdit.new()
var _target_box: LineEdit = LineEdit.new()
var _status: Label = Label.new()
var _copy: Button = Button.new()
var _started: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	column.custom_minimum_size = Vector2(520, 0)
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	var title: Label = Label.new()
	title.text = "Pirate Game: connection test"
	title.add_theme_font_size_override("font_size", 28)
	column.add_child(title)
	_name_box.text = "Pirate"
	_name_box.placeholder_text = "Your name"
	_target_box.placeholder_text = "Host's Steam ID, or an address like 100.64.0.5"
	column.add_child(_name_box)
	_button(column, "Host through Steam", _host_steam)
	_button(column, "Host by address", _host_direct)
	column.add_child(_target_box)
	_button(column, "Join", _join)
	_button(column, "Leave", func() -> void: net.leave("You left."))
	_copy.text = "Copy my Steam ID"
	_copy.visible = false
	_copy.pressed.connect(func() -> void: DisplayServer.clipboard_set(str(Transport.steam_id())))
	column.add_child(_copy)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(0, 260)
	column.add_child(_status)
	net.left.connect(func(reason: String) -> void: _status.text = reason)


func _button(parent: Control, text: String, action: Callable) -> void:
	var button: Button = Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)


func _host_steam() -> void:
	var problem: String = Transport.steam_start()
	if problem != "":
		_status.text = problem
		return
	net.host(Transport.steam_host(), _name_box.text)
	_copy.visible = net.is_active()


func _host_direct() -> void:
	net.host(Transport.direct_host(int(Options.number("port", Session.DEFAULT_PORT))), _name_box.text)


func _join() -> void:
	var target: String = _target_box.text.strip_edges()
	if target.length() == 17 and target.is_valid_int():
		var problem: String = Transport.steam_start()
		if problem != "":
			_status.text = problem
			return
		net.join(Transport.steam_client(target.to_int()), _name_box.text)
	elif target != "":
		net.join(Transport.direct_client(target, Session.DEFAULT_PORT), _name_box.text)
	else:
		return
	_status.text = "Connecting..."


func _process(delta: float) -> void:
	if net.players.is_empty():
		_started = 0.0
		return
	_started += delta
	var lines: PackedStringArray = ["Connected for %d:%02d" % [int(_started) / 60, int(_started) % 60]]
	if net.is_host() and Transport.steam_id() != 0:
		lines.append("Your Steam ID: %d" % Transport.steam_id())
	if not net.is_host():
		lines.append("Round trip to host: %d ms" % roundi(clock.round_trip() * 1000.0))
	lines.append("Players:")
	for player: PlayerInfo in net.players.values():
		lines.append("  " + player.name)
	_status.text = "\n".join(lines)
