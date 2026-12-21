class_name RulesPage
extends VBoxContainer
## The host's switches and dials, on the pause menu. Every feature and every dial shows up by itself.

signal closed()

var game: Game

var _rows: Array[Callable] = []


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	add_child(Look.label("Rules for everyone", Look.HEADING))
	add_child(Look.label("Changes count at once, for the whole crew.", Look.SMALL))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(430, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var list: VBoxContainer = Look.column()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for id: StringName in game.net.features.ids():
		_add_switch(list, id)
	for key: String in Dials.kinds():
		_add_dial(list, key, Dials.kinds()[key])
	add_child(Look.button("Back to normal", game.rules.back_to_usual))
	add_child(Look.button("Back", func() -> void: closed.emit()))
	game.rules.changed.connect(refresh)
	visibility_changed.connect(refresh)
	refresh()


func refresh() -> void:
	for row: Callable in _rows:
		row.call()


func _add_switch(list: Control, id: StringName) -> void:
	var button: Button = Look.button("", func() -> void: game.rules.switch(id, not game.net.features.on_now(id)))
	button.name = id
	list.add_child(button)
	_rows.append(func() -> void:
		button.text = "%s: %s" % [game.net.features.title(id), "on" if game.net.features.on_now(id) else "off"])


func _add_dial(list: Control, key: String, dial: Dictionary) -> void:
	var title: Label = Look.label("")
	list.add_child(title)
	var slider: HSlider = HSlider.new()
	slider.name = key.replace(".", "_")
	slider.min_value = dial["least"]
	slider.max_value = dial["most"]
	slider.step = dial["step"]
	slider.custom_minimum_size.y = 28.0
	slider.value_changed.connect(func(value: float) -> void: game.rules.turn(key, value))
	list.add_child(slider)
	_rows.append(func() -> void:
		var now: float = Tuning.number(key)
		var usual: float = Tuning.usual(key)
		slider.set_value_no_signal(now)
		title.text = "%s: %s%s" % [dial["name"], String.num(now, 2),
				"" if is_equal_approx(now, usual) else "  (usually %s)" % String.num(usual, 2)])
