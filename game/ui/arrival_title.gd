class_name ArrivalTitle
extends CanvasLayer
## Shows an island's name for a few seconds when the player reaches it.
## They have to get well away before it shows again, so walking along the beach doesn't repeat it.

var game: Game

var _label: Label = Label.new()
var _near: Island = null
var _left: float = 0.0


func _ready() -> void:
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 40)
	_label.add_theme_color_override("font_color", Look.PARCHMENT)
	_label.add_theme_color_override("font_outline_color", Look.INK)
	_label.add_theme_constant_override("outline_size", 12)
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 130)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_label)


func _process(delta: float) -> void:
	var world: World = game.ground as World
	if world == null or game.player == null:
		_label.text = ""
		_near = null
		return
	var place: Vector3 = game.player.motor.world_position()
	_label.text = step(world.terrain.generator.map, Vector2(place.x, place.z), delta)
	_label.modulate.a = clampf(_left, 0.0, 1.0)


## Returns the name to show now, or "".
func step(map: IslandMap, place: Vector2, delta: float) -> String:
	_left -= delta
	var island: Island = map.at(place)
	if island != null and island != _near and island.away(place) <= Tuning.number("world.arrival_distance"):
		_near = island
		_left = Tuning.number("world.arrival_seconds")
	elif _near != null and _near.away(place) > Tuning.number("world.arrival_leave"):
		_near = null
	return _near.title if _near != null and _left > 0.0 else ""
