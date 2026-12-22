class_name EmoteWheel
extends CanvasLayer
## Hold B for a wheel of emotes, move the mouse toward one, and let go. In the middle, nothing happens.
## The mouse wheel turns to the next page when there are more than fit.

const PAGE: int = 8
const INNER: float = 62.0
const OUTER: float = 190.0

var game: Game
var is_open: bool = false
var page: int = 0

var _face: Control = Control.new()
## How far the mouse has moved from the middle.
var _aim: Vector2 = Vector2.ZERO


func _ready() -> void:
	layer = 2
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_face)
	add_child(_face)
	hide()


## What letting go would do now, or &"".
func chosen() -> StringName:
	var shown: Array[StringName] = on_page()
	if _aim.length() < INNER or shown.is_empty():
		return &""
	# The first is at the top, and they go around clockwise.
	return shown[posmod(roundi((_aim.angle() + PI / 2.0) / TAU * shown.size()), shown.size())]


func on_page() -> Array[StringName]:
	return EmoteCatalog.kinds().keys().slice(page * PAGE, (page + 1) * PAGE)


func pages() -> int:
	return ceili(float(EmoteCatalog.kinds().size()) / PAGE)


func _input(event: InputEvent) -> void:
	if game.player == null:
		return
	var key: InputEventKey = event as InputEventKey
	if key != null and key.physical_keycode == KEY_B and not key.echo:
		if key.pressed and MouseGrab.is_held() and game.net.features.on(&"emotes"):
			_aim = Vector2.ZERO
			_set_open(true)
		elif not key.pressed and is_open:
			_set_open(false)
			if chosen() != &"":
				game.emotes.start(chosen())
	elif is_open and event is InputEventMouse:
		# The camera and the trigger wait while the wheel has the mouse.
		get_viewport().set_input_as_handled()
		if event is InputEventMouseMotion:
			_aim = (_aim + (event as InputEventMouseMotion).relative).limit_length(OUTER)
		elif event.is_pressed():
			match (event as InputEventMouseButton).button_index:
				MOUSE_BUTTON_WHEEL_UP:
					page = posmod(page - 1, pages())
				MOUSE_BUTTON_WHEEL_DOWN:
					page = posmod(page + 1, pages())
		_face.queue_redraw()


func _process(_delta: float) -> void:
	if is_open and (game.player == null or not MouseGrab.is_held() or not game.net.features.on(&"emotes")):
		_set_open(false)
	if is_open:
		_face.queue_redraw()


func _set_open(now: bool) -> void:
	is_open = now
	visible = now
	_face.queue_redraw()


func _draw_face() -> void:
	var middle: Vector2 = _face.size / 2.0
	var shown: Array[StringName] = on_page()
	var share: float = TAU / shown.size()
	_face.draw_circle(middle, OUTER + 8.0, Look.TRIM)
	for i: int in shown.size():
		var at: float = i * share - PI / 2.0
		var lit: bool = shown[i] == chosen()
		var edge: PackedVector2Array = []
		for step: int in 13:
			edge.append(middle + Vector2.from_angle(at + share * (step / 12.0 - 0.5) * 0.97) * OUTER)
		for step: int in 13:
			edge.append(middle + Vector2.from_angle(at + share * (0.5 - step / 12.0) * 0.97) * INNER)
		_face.draw_colored_polygon(edge, Look.GOLD if lit else Look.PARCHMENT)
		var kind: EmoteKind = EmoteCatalog.kind(shown[i])
		_write(kind.title, middle + Vector2.from_angle(at) * (INNER + OUTER) / 2.0, Look.INK if lit or game.emotes.can(kind.id) else Color(Look.FADED_INK, 0.6))
	_face.draw_circle(middle, INNER - 4.0, Look.PLANK)
	if pages() > 1:
		_write("%d / %d" % [page + 1, pages()], middle, Look.PARCHMENT)
	_face.draw_circle(middle + _aim, 6.0, Look.TRIM)
	_face.draw_circle(middle + _aim, 4.0, Look.RED)


## Each word on its own line, around this place.
func _write(words: String, at: Vector2, color: Color) -> void:
	var font: Font = _face.get_theme_default_font()
	var lines: PackedStringArray = words.split(" ")
	for i: int in lines.size():
		var wide: float = font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		_face.draw_string(font, at + Vector2(-wide / 2.0, 6.0 + 19.0 * (i - (lines.size() - 1) / 2.0)), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, color)
