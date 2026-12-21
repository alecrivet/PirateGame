class_name SettingsPage
extends VBoxContainer
## A slider for everything in data/settings.json. Changes count at once and are remembered.

signal closed()


func _init() -> void:
	add_theme_constant_override("separation", 6)
	add_child(Look.label("Settings", Look.HEADING))
	for id: StringName in Settings.kinds():
		_add_slider(id, Settings.kinds()[id])
	add_child(Look.button("Back", func() -> void: closed.emit()))


func _add_slider(id: StringName, kind: Dictionary) -> void:
	var title: Label = Look.label(kind["name"])
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var amount: Label = Label.new()
	var top: HBoxContainer = HBoxContainer.new()
	top.add_child(title)
	top.add_child(amount)
	add_child(top)
	var slider: HSlider = HSlider.new()
	slider.name = id
	slider.min_value = kind["least"]
	slider.max_value = kind["most"]
	slider.step = kind["step"]
	slider.custom_minimum_size.y = 28.0
	slider.value_changed.connect(func(value: float) -> void:
		Settings.choose(id, value)
		amount.text = _percent(value))
	add_child(slider)
	add_child(Look.label(kind["about"], Look.SMALL))
	# The main menu and the pause menu each have this page, so take in what was chosen on the other.
	visibility_changed.connect(func() -> void:
		slider.set_value_no_signal(Settings.number(id))
		amount.text = _percent(Settings.number(id)))
	slider.set_value_no_signal(Settings.number(id))
	amount.text = _percent(Settings.number(id))


func _percent(value: float) -> String:
	return "%d%%" % roundi(value * 100.0)
