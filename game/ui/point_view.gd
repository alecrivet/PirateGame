class_name PointView
extends Control
## Hold V to see what you'd point at, and let go to point at it. A quick tap does both.

## Looking for a name takes some work, so not every frame.
const LOOK_SECONDS: float = 0.1

var game: Game

var _words: Label = Label.new()
var _since_look: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_words.offset_top += 26
	_words.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_words.add_theme_font_size_override("font_size", 20)
	_words.add_theme_constant_override("outline_size", 8)
	_words.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	add_child(_words)


func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or key.physical_keycode != KEY_V or key.echo or game.player == null:
		return
	if key.pressed and MouseGrab.is_held() and game.net.features.on(&"pointing"):
		game.pointing.looking = true
		_since_look = LOOK_SECONDS
	elif not key.pressed and game.pointing.looking:
		game.pointing.looking = false
		game.pointing.point()


func _process(delta: float) -> void:
	# A menu came up in between.
	if not MouseGrab.is_held() or not game.net.features.on(&"pointing"):
		game.pointing.looking = false
	visible = game.pointing.looking
	if not visible:
		return
	_since_look += delta
	if _since_look >= LOOK_SECONDS:
		_since_look = 0.0
		var sight: Sight = game.pointing.seen()
		_words.text = sight.title if sight != null else ""
