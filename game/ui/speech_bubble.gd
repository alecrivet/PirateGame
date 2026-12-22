class_name SpeechBubble
extends Label
## A single live line above the speaker's drawn head, even on a rocking deck.

var _age: float = 0.0


func show_words(words: String) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	theme = Look.theme()
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Look.PARCHMENT
	box.border_color = Look.TRIM
	box.set_border_width_all(3)
	box.set_content_margin_all(10)
	add_theme_stylebox_override("normal", box)
	text = words
	var width: float = minf(get_minimum_size().x, 300.0)
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	size = Vector2(width, 0)
	# The full line stays in the corner even when it won't fit above a head.
	if get_line_count() > 3:
		max_lines_visible = 3
		text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	size.y = get_minimum_size().y
	hide()


func follow(game: Game, id: int, delta: float) -> bool:
	_age += delta
	var left: float = Tuning.number("chat.bubble_seconds") - _age
	if left <= 0:
		return false
	var pirate: PirateVisual = game.visual_of(id)
	visible = pirate != null and pirate.is_visible_in_tree()
	if not visible:
		return true
	var camera: Camera3D = game.player.camera
	var at: Vector3 = pirate.global_position + Vector3.UP * Tuning.number("chat.bubble_height")
	var distance: float = pirate.global_position.distance_to(game.player.visual.global_position)
	visible = distance <= Tuning.number("chat.range") and camera.is_position_in_frustum(at)
	if not visible:
		return true
	var point: Vector2 = camera.unproject_position(at)
	position = point - Vector2(size.x * 0.5, size.y + 24)
	position.x = clampf(position.x, 0, get_viewport_rect().size.x - size.x)
	modulate.a = clampf(left, 0.0, 1.0)
	return true


func _draw() -> void:
	var tip: Vector2 = Vector2(size.x * 0.5, size.y)
	draw_rect(Rect2(tip - Vector2(7, 3), Vector2(14, 10)), Look.TRIM)
	draw_rect(Rect2(tip - Vector2(4, 3), Vector2(8, 7)), Look.PARCHMENT)
