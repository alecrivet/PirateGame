class_name HealthView
extends Control
## How hurt you are, as a row of blocks that only shows when something is wrong, and what to do
## when you're down.

const BLOCK: float = 18.0
const GAP: float = 5.0
const EDGE: float = 3.0
const CORNER: Vector2 = Vector2(20.0, 20.0)

var game: Game

var _words: Label = Label.new()


func _init(owner_game: Game) -> void:
	game = owner_game
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.add_theme_font_size_override("font_size", 30)
	_words.add_theme_constant_override("outline_size", 10)
	_words.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_words.add_theme_color_override("font_color", Look.PARCHMENT)
	_words.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_words.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_words.offset_top += 110.0
	add_child(_words)


## Blocks of health gone.
func harm() -> float:
	return game.conditions.of(game.player.id).stat(&"harm") if game.player != null else 0.0


func words() -> String:
	if game.player == null or not game.rescue.helpless(game.player.id):
		return ""
	return "You're down! A friend can haul you up.\nBack to the dock in %d" % ceili(game.rescue.seconds_left(game.player.id))


func _process(_delta: float) -> void:
	_words.text = words()
	queue_redraw()


func _draw() -> void:
	if harm() <= 0.0:
		return
	var blocks: int = int(Tuning.number("hud.health_blocks"))
	var left: int = blocks - mini(int(harm()), blocks)
	for i: int in blocks:
		var at: Vector2 = CORNER + Vector2(i * (BLOCK + GAP), 0.0)
		draw_rect(Rect2(at, Vector2.ONE * BLOCK), Look.TRIM)
		var inside: Color = Look.RED if i < left else Color(Look.INK, 0.7)
		draw_rect(Rect2(at + Vector2.ONE * EDGE, Vector2.ONE * (BLOCK - EDGE * 2.0)), inside)
