class_name AimView
extends Control
## A dot while holding something to throw. Around it, a gun has a ring that fills as it is loaded.

const RADIUS: float = 13.0
const PAPER: Color = Color(1, 1, 1, 0.9)
const INK: Color = Color(0, 0, 0, 0.55)

var game: Game


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	visible = game.player != null and (game.player.aiming or game.throwing.can_throw()) and not game.player.is_steering() and MouseGrab.is_held()
	queue_redraw()


func _draw() -> void:
	if game.player == null:
		return
	var middle: Vector2 = size / 2.0
	var loaded: float = game.guns.loaded()
	draw_circle(middle, 3.0, INK)
	draw_circle(middle, 2.0, PAPER)
	if not game.player.aiming:
		return
	draw_arc(middle, RADIUS, 0.0, TAU, 32, INK, 4.0, true)
	draw_arc(middle, RADIUS, -PI / 2.0, -PI / 2.0 + TAU * loaded, 32, PAPER if loaded >= 1.0 else Color("ff9a2e"), 2.0, true)
