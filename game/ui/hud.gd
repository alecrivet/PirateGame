class_name Hud
extends CanvasLayer
## Prompts and short messages during play.

var game: Game
## Hides the prompt while a screen covers the game.
var quiet: bool = false

var _prompt: Label = Label.new()
var _notice: Label = Label.new()
var _conditions: Label = Label.new()
var _sea_title: Label = Label.new()
var _sea_titles: SeaTitles


func _ready() -> void:
	_sea_titles = SeaTitles.new(game.ground.sea)
	add_child(HealthView.new(game))
	for label: Label in [_prompt, _notice, _conditions, _sea_title]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 22)
		label.add_theme_constant_override("outline_size", 8)
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		add_child(label)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 90)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 40)
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_sea_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 80)
	_sea_title.grow_horizontal = Control.GROW_DIRECTION_BOTH

	_conditions.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 20)
	# Above the hotbar and the prompt, which long lines would run into.
	_conditions.offset_bottom -= 130
	_conditions.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_conditions.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _process(delta: float) -> void:
	# Without a kind it is only news, such as a full backpack.
	_prompt.text = ("E: " if game.interaction.kind != &"" else "") + game.interaction.prompt
	_prompt.visible = not quiet
	_notice.text = _notice_text()
	_conditions.text = _conditions_text()
	_sea_title.text = _sea_title_text(delta)


## Such as "Drunk x2: Braver, bouncier, and no longer in charge of your feet.", one to a line.
func _conditions_text() -> String:
	if game.player == null:
		return ""
	var own: Conditions = game.conditions.of(game.player.id)
	var lines: PackedStringArray = []
	for id: StringName in own.current():
		var kind: ConditionKind = ConditionCatalog.kind(id)
		lines.append("%s%s: %s" % [kind.title, " x%d" % own.level(id) if own.level(id) > 1 else "", kind.about])
	return "\n".join(lines)


func _notice_text() -> String:
	if game.player == null:
		return ""
	var ship: Ship = game.player.motor.ship
	if ship == null:
		return ""
	if ship.state.aground:
		return "Aground! Furl the sail to drift free." if ship.state.sail > 0.01 else "Drifting free..."
	if game.player.is_steering():
		return "A and D to steer"
	return ""


func _sea_title_text(delta: float) -> String:
	if game.player == null:
		return ""
	var place: Vector3 = game.player.motor.world_position()
	var at: Vector2 = Vector2(place.x, place.z)
	# The sea's biomes carry on under the islands, where nobody should read about them.
	return "" if game.ground.is_land(at, 0.0) else _sea_titles.step(at, delta)
