class_name Look
extends RefCounted
## How every menu looks: parchment in a wooden frame, with plank buttons. Set a screen's theme to Look.theme().
## Colors come from the palette in docs/design/art-bible.md.

const PLANK: Color = Color("8E5832")
const PLANK_LIT: Color = Color("A86B3E")
const TRIM: Color = Color("503220")
const PARCHMENT: Color = Color("EEE4CA")
const RED: Color = Color("9E2A24")
const GOLD: Color = Color("ECB840")
const INK: Color = Color("3A2417")
const FADED_INK: Color = Color("7A6450")

## Label styles, for theme_type_variation.
const HEADING: StringName = &"Heading"
const SMALL: StringName = &"SmallPrint"
const TROUBLE: StringName = &"Trouble"

static var _theme: Theme = null


static func theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


static func label(text: String, style: StringName = &"") -> Label:
	var made: Label = Label.new()
	made.text = text
	made.theme_type_variation = style
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return made


static func button(text: String, action: Callable) -> Button:
	var made: Button = Button.new()
	made.text = text
	made.pressed.connect(action)
	return made


static func column() -> VBoxContainer:
	var made: VBoxContainer = VBoxContainer.new()
	made.add_theme_constant_override("separation", 10)
	return made


static func _build() -> Theme:
	var look: Theme = Theme.new()
	look.default_font_size = 18
	look.set_stylebox("panel", "PanelContainer", _box(PARCHMENT, TRIM, 6, 22))

	# A plank is thicker below, and sinks when it's pressed.
	for state: Array in [["normal", PLANK, TRIM], ["hover", PLANK_LIT, GOLD], ["disabled", FADED_INK, FADED_INK]]:
		var plank: StyleBoxFlat = _box(state[1], state[2], 3, 9)
		plank.border_width_bottom = 8
		look.set_stylebox(state[0], "Button", plank)
	for state: String in ["pressed", "hover_pressed"]:
		var pushed: StyleBoxFlat = _box(TRIM, GOLD, 3, 9)
		pushed.border_width_top = 6
		look.set_stylebox(state, "Button", pushed)
	look.set_stylebox("focus", "Button", _outline())
	look.set_color("font_disabled_color", "Button", Color(PARCHMENT, 0.6))
	for state: String in ["font_color", "font_hover_color", "font_focus_color"]:
		look.set_color(state, "Button", PARCHMENT)
	for state: String in ["font_pressed_color", "font_hover_pressed_color"]:
		look.set_color(state, "Button", GOLD)
	look.set_font_size("font_size", "Button", 20)

	look.set_stylebox("normal", "LineEdit", _box(Color("FBF5E4"), TRIM, 3, 9))
	look.set_stylebox("focus", "LineEdit", _outline())
	look.set_color("font_color", "LineEdit", INK)
	look.set_color("font_placeholder_color", "LineEdit", Color(INK, 0.45))
	look.set_color("caret_color", "LineEdit", INK)
	look.set_color("selection_color", "LineEdit", Color(GOLD, 0.6))

	look.set_color("font_color", "Label", INK)
	_label_style(look, HEADING, INK, 26)
	_label_style(look, SMALL, FADED_INK, 14)
	_label_style(look, TROUBLE, RED, 18)

	var rail: StyleBoxFlat = _box(TRIM, TRIM, 0, 4)
	look.set_stylebox("slider", "HSlider", rail)
	for state: String in ["grabber_area", "grabber_area_highlight"]:
		look.set_stylebox(state, "HSlider", _box(GOLD, TRIM, 2, 4))
	look.set_icon("grabber", "HSlider", _block(PLANK))
	look.set_icon("grabber_highlight", "HSlider", _block(PLANK_LIT))
	return look


static func _label_style(look: Theme, style: StringName, color: Color, size: int) -> void:
	look.set_type_variation(style, "Label")
	look.set_color("font_color", style, color)
	look.set_font_size("font_size", style, size)


## Square corners, because everything here is made of blocks.
static func _box(fill: Color, edge: Color, width: int, margin: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_content_margin_all(margin)
	return box


## Drawn over a control to show the keyboard is on it.
static func _outline() -> StyleBoxFlat:
	var box: StyleBoxFlat = _box(Color.TRANSPARENT, GOLD, 3, 9)
	box.draw_center = false
	return box


## The handle of a slider.
static func _block(fill: Color) -> ImageTexture:
	var image: Image = Image.create_empty(16, 26, false, Image.FORMAT_RGBA8)
	image.fill(TRIM)
	image.fill_rect(Rect2i(3, 3, 10, 16), fill)
	return ImageTexture.create_from_image(image)
