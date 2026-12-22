class_name ChatView
extends CanvasLayer
## Recent speech in the corner. Opening the editor brings back faded lines.

var game: Game
var _scroll: ScrollContainer = ScrollContainer.new()
var _lines: VBoxContainer = VBoxContainer.new()
var _editor: HBoxContainer = HBoxContainer.new()
var _channel: Label = Label.new()
var _entry: LineEdit = LineEdit.new()
var _nearby: bool
var _ages: Dictionary[Label, float] = {}
var _bubbles: Dictionary[int, SpeechBubble] = {}


func _ready() -> void:
	layer = 3
	_scroll.position = HealthView.CORNER + Vector2.DOWN * (HealthView.BLOCK + 10)
	_scroll.size = Vector2(400, 280)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_lines)
	add_child(_scroll)
	_lines.resized.connect(_fit)
	_editor.theme = Look.theme()
	_editor.size.x = _scroll.size.x
	_editor.add_child(_channel)
	_channel.add_theme_stylebox_override("normal", _backing(Look.GOLD))
	_channel.add_theme_color_override("font_color", Look.GOLD)
	_channel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_channel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_entry.max_length = int(Tuning.number("chat.max_length"))
	_entry.placeholder_text = "Enter to send   ·   Esc to cancel"
	_entry.context_menu_enabled = false
	_entry.text_submitted.connect(_send)
	_editor.add_child(_entry)
	_editor.hide()
	add_child(_editor)
	_fit()
	game.chat.received.connect(_receive)
	game.net.player_removed.connect(_remove_bubble)
	game.net.left.connect(_clear)


func _fit() -> void:
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)
	_editor.position = _scroll.position + Vector2(0, minf(_lines.size.y, _scroll.size.y) + 4)


func typing() -> bool:
	return _editor.visible


func _input(event: InputEvent) -> void:
	if game.player == null:
		return
	var key: InputEventKey = event as InputEventKey
	if typing():
		# Keep clicks off hotbar slots and Tab out of the menu focus chain.
		if event is InputEventMouse:
			var at: Vector2 = (event as InputEventMouse).position
			if not _entry.get_global_rect().has_point(at) and not _scroll.get_global_rect().has_point(at):
				get_viewport().set_input_as_handled()
		elif key != null and key.pressed and key.keycode in [KEY_ESCAPE, KEY_TAB]:
			get_viewport().set_input_as_handled()
			if key.keycode == KEY_ESCAPE:
				_close()
	elif MouseGrab.is_held() and key != null and key.pressed and not key.echo and key.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		MouseGrab.release()
		_nearby = key.shift_pressed
		_channel.text = "Nearby" if _nearby else "Crew"
		_editor.show()
		_entry.grab_focus()
		_fit()


func _send(text: String) -> void:
	if not text.strip_edges().is_empty():
		game.chat.say(text, _nearby)
	_close()


func _close() -> void:
	_entry.clear()
	_editor.hide()
	if game.player != null:
		MouseGrab.hold()


func _receive(id: int, speaker: String, text: String, nearby: bool, replay: bool) -> void:
	var action: bool = text.begins_with("/me ")
	var words: String = "* %s %s" % [speaker, text.substr(4)] if action else "%s: %s" % [speaker, text]
	var line: Label = Look.label(("[Nearby] " if nearby else "") + words)
	line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	line.add_theme_stylebox_override("normal", _backing(Look.GOLD if nearby else Look.PLANK_LIT))
	line.add_theme_color_override("font_color", Look.GOLD if action else Look.PARCHMENT)
	_lines.add_child(line)
	_ages[line] = 0.0
	if _ages.size() > int(Tuning.number("chat.history")):
		_remove_line(_lines.get_child(0))
	if not replay:
		_remove_bubble(id)
		var bubble: SpeechBubble = SpeechBubble.new()
		add_child(bubble)
		bubble.show_words(words if action else text)
		_bubbles[id] = bubble


func _process(delta: float) -> void:
	visible = game.player != null and (typing() or MouseGrab.is_held())
	if game.player == null:
		return
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if typing() else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	for line: Label in _ages:
		_ages[line] += delta
		var left: float = Tuning.number("chat.visible_seconds") - _ages[line]
		line.visible = typing() or left > 0
		line.modulate.a = 1.0 if typing() else clampf(left, 0.0, 1.0)
	for id: int in _bubbles.keys():
		if not _bubbles[id].follow(game, id, delta):
			_remove_bubble(id)


func _remove_bubble(id: int) -> void:
	if _bubbles.has(id):
		_bubbles[id].queue_free()
		_bubbles.erase(id)


func _remove_line(line: Label) -> void:
	_ages.erase(line)
	_lines.remove_child(line)
	line.queue_free()


func _clear(_reason: String) -> void:
	_close()
	for line: Label in _ages.keys():
		_remove_line(line)
	for id: int in _bubbles.keys():
		_remove_bubble(id)


func _backing(accent: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0.09, 0.07, 0.06, 0.84)
	box.border_color = accent
	box.border_width_left = 4
	box.set_content_margin_all(6)
	box.content_margin_left = 12
	return box
