class_name Shovel
extends Node3D
## Digs with whatever is in hand, if its data says it can: left click digs, right click piles up and Q
## levels to where you stand. Hold to keep going. Outlines the block that would change, in red with the
## reason if it can't.

const NONE: int = -1
## After letting go, keep showing the last thing tried for this long, or nobody could read why it failed.
const LINGER: float = 1.2
## Stop waiting for the host after this. The message or its answer was lost along with the connection.
const PATIENCE: float = 2.0
const FINE: Color = Color(1.0, 0.97, 0.88)
const REFUSED: Color = Color(0.95, 0.25, 0.16)
const EDGE: float = 0.04

var game: Game
var screen: InventoryScreen

## The DigRules.Action whose button is down, or NONE.
var _holding: int = NONE
## Pressed but not done yet, so even the quickest click counts.
var _pressed: bool = false
## The last thing tried.
var _showing: DigRules.Action = DigRules.Action.DIG
var _show_left: float = 0.0
## What the host said was wrong, when this PC didn't know.
var _news: String = ""
var _rest: float = 0.0
var _waiting: float = 0.0
## Height of the ground last stood on, so jumping doesn't change what level means.
var _footing: float = 0.0
var _outline: MeshInstance3D = MeshInstance3D.new()
var _paint: StandardMaterial3D = StandardMaterial3D.new()
var _words: Label = Label.new()


func _ready() -> void:
	name = "Shovel"
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_outline.mesh = _frame()
	_outline.material_override = _paint
	_outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outline.visible = false
	add_child(_outline)
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 124)
	_words.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_words.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_words.add_theme_font_size_override("font_size", 16)
	_words.add_theme_constant_override("outline_size", 6)
	_words.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	layer.add_child(_words)
	game.digging.answered.connect(_on_answered)


## The backpack slot in hand. The only place that knows where that comes from.
func _in_hand() -> int:
	return screen.chosen


func _unhandled_input(event: InputEvent) -> void:
	var action: int = NONE
	if event is InputEventMouseButton:
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT:
				action = DigRules.Action.DIG
			MOUSE_BUTTON_RIGHT:
				action = DigRules.Action.RAISE
	elif event is InputEventKey and not event.is_echo() and (event as InputEventKey).physical_keycode == KEY_Q:
		action = DigRules.Action.LEVEL
	if action == NONE:
		return
	if not event.is_pressed():
		if action == _holding:
			_holding = NONE
	elif _can_dig():
		_holding = action
		_showing = action as DigRules.Action
		_pressed = true
		_news = ""


func _physics_process(delta: float) -> void:
	_rest -= delta
	_waiting -= delta
	_show_left -= delta
	if not _can_dig():
		_holding = NONE
		_pressed = false
		_outline.visible = false
		_words.text = ""
		return
	var motor: PlayerMotor = game.player.motor
	if motor.is_on_floor() or motor.mode == PlayerMotor.Mode.SWIM:
		_footing = motor.world_position().y
	var trying: bool = _holding != NONE or _pressed
	if trying:
		_show_left = LINGER
	elif _show_left <= 0.0:
		_showing = DigRules.Action.DIG
		_news = ""
	var column: Vector2i = _aim()
	if column == DigRules.NOWHERE:
		_pressed = false
		_draw(null, "")
		return
	var action: DigRules.Action = _showing
	if action == DigRules.Action.LEVEL:
		action = game.digging.rules.toward(column, _footing)
	var is_level: bool = action == DigRules.Action.LEVEL
	var plan: DigRules.Plan = game.digging.plan(DigRules.Action.DIG if is_level else action, column)
	var refusal: String = "Level with your feet" if is_level else plan.refusal
	if refusal != "":
		_pressed = false
	elif trying and _rest <= 0.0 and _waiting <= 0.0:
		_rest = DigWorld.speed_of(game.items.pack(), _in_hand())
		_waiting = PATIENCE
		_pressed = false
		game.digging.ask(plan, _in_hand())
	_draw(plan, refusal if refusal != "" else _news)


func _can_dig() -> bool:
	return (game.player != null and game.digging.is_on() and MouseGrab.is_held() and not screen.is_open
			and not game.player.is_steering() and game.player.motor.mode != PlayerMotor.Mode.LADDER
			and DigWorld.speed_of(game.items.pack(), _in_hand()) > 0.0)


## The column in the middle of the picture, measured from beside the player's head instead of the camera behind them.
func _aim() -> Vector2i:
	var camera: Camera3D = game.player.camera
	var way: Vector3 = -camera.global_basis.z
	var head: Vector3 = game.player.motor.world_position() + Vector3.UP * CameraRig.HEAD
	var behind: Vector3 = camera.global_position
	return game.digging.rules.aim(behind + way * maxf((head - behind).dot(way), 0.0), way)


func _on_answered(reason: String) -> void:
	_waiting = 0.0
	_news = reason


func _draw(plan: DigRules.Plan, refusal: String) -> void:
	_outline.visible = plan != null
	if plan != null:
		_outline.position = Vector3(plan.block())
		_paint.albedo_color = FINE if refusal == "" else REFUSED
	var pile: String = "pile up"
	if plan != null and plan.adds() and plan.item != &"":
		pile = "pile up %s (%d left)" % [ItemCatalog.kind(plan.item).title.to_lower(), game.items.pack().total(plan.item)]
	_words.text = refusal if refusal != "" else "Left click: dig    Right click: %s    Q: level" % pile
	_words.modulate = Color(1.0, 0.6, 0.5) if refusal != "" else Color.WHITE


## The twelve edges of a block, a little outside it.
static func _frame() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	for axis: int in 3:
		for corner: int in 4:
			var bar: BoxMesh = BoxMesh.new()
			bar.size = Vector3.ONE * EDGE
			bar.size[axis] = 1.0 + EDGE
			var middle: Vector3 = Vector3.ONE * 0.5
			middle[(axis + 1) % 3] = corner % 2
			middle[(axis + 2) % 3] = floori(corner / 2.0)
			tool.append_from(bar, 0, Transform3D(Basis.IDENTITY, middle))
	return tool.commit()
