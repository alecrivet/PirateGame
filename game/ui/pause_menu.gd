class_name PauseMenu
extends CanvasLayer
## Opened with Escape during play. The game goes on behind it, because friends are still playing.

## The menu was opened or closed.
signal toggled(now: bool)

const LEAVE: String = "Leave the game"
const END: String = "End the game for everyone"

var game: Game

var _main: VBoxContainer = Look.column()
var _settings: SettingsPage = SettingsPage.new()
var _rules: RulesPage = RulesPage.new()
var _open_rules: Button = Look.button("Rules for everyone", _show_rules.bind(true))
var _crew: Label = Look.label("")
var _invite: Label = Look.label("", Look.SMALL)
var _resume: Button = Look.button("Back to the game", close)
var _copy: Button = Look.button("", _copy_steam_id)
var _leave: Button = Look.button("", _on_leave)
var _sure: bool = false


func _ready() -> void:
	layer = 10
	hide()
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.theme = Look.theme()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var middle: CenterContainer = CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(middle)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size.x = 430.0
	middle.add_child(panel)
	var inside: VBoxContainer = VBoxContainer.new()
	panel.add_child(inside)
	inside.add_child(_main)
	inside.add_child(_settings)
	_rules.game = game
	inside.add_child(_rules)
	_main.add_child(Look.label("The sea won't wait", Look.HEADING))
	_main.add_child(_crew)
	_main.add_child(Look.label("Enter for crew chat   ·   Shift+Enter for nearby", Look.SMALL))
	_main.add_child(_resume)
	_main.add_child(Look.button("Return to the dock", _return_to_dock))
	_main.add_child(Look.button("Settings", _show_settings.bind(true)))
	_main.add_child(_open_rules)
	_main.add_child(_copy)
	_main.add_child(_invite)
	_main.add_child(_leave)
	_settings.closed.connect(_show_settings.bind(false))
	_rules.closed.connect(_show_rules.bind(false))
	# However the game ends, the main menu takes over from here.
	game.net.left.connect(func(_reason: String) -> void: _set_open(false))


func open() -> void:
	if game.player == null:
		return
	_sure = false
	_copy.text = "Copy my Steam ID"
	MouseGrab.release()
	_set_open(true)
	_show_settings(false)


func close() -> void:
	_set_open(false)
	MouseGrab.hold()


## One step back: from the settings to the menu, and from there to the game.
func back() -> void:
	if _settings.visible or _rules.visible:
		_show_settings(false)
	else:
		close()


func open_settings() -> void:
	open()
	_show_settings(true)


func _process(_delta: float) -> void:
	if not visible:
		return
	var names: Array = game.net.players.values().map(func(p: PlayerInfo) -> String: return p.name)
	_crew.text = "Crew: " + ", ".join(names)
	var hosting: bool = game.net.is_host()
	# Steam may be running while this game is hosted by address.
	var on_steam: bool = Transport.steam_id() != 0 and not multiplayer.multiplayer_peer is ENetMultiplayerPeer
	_open_rules.visible = hosting
	_copy.visible = hosting and on_steam
	_invite.visible = hosting
	_invite.text = "Send it to your friends so they can join." if on_steam \
			else "Friends join with this PC's address, on port %d." % int(Options.number("port", Session.DEFAULT_PORT))
	_leave.text = "Everyone gets sent home. Sure?" if _sure else (END if hosting else LEAVE)


func _set_open(now: bool) -> void:
	if visible != now:
		visible = now
		toggled.emit(now)


func _show_settings(now: bool) -> void:
	_rules.visible = false
	_settings.visible = now
	_main.visible = not now
	if not now:
		_resume.grab_focus()


func open_rules() -> void:
	open()
	_show_rules(true)


func _show_rules(now: bool) -> void:
	_show_settings(false)
	_rules.visible = now
	_main.visible = not now


func _return_to_dock() -> void:
	game.return_to_dock()
	close()


func _copy_steam_id() -> void:
	DisplayServer.clipboard_set(str(Transport.steam_id()))
	_copy.text = "Copied!"


## The host's game ends for everyone, so ask twice.
func _on_leave() -> void:
	if game.net.is_host() and game.net.players.size() > 1 and not _sure:
		_sure = true
		return
	game.net.leave()
