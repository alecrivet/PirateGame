class_name MarkerView
extends Control
## Draws every marker over the game: a diamond with a name and a distance. One that's out of view
## waits at the edge of the screen, with an arrow showing which way to turn.

const MARGIN: float = 56.0
const SIZE: float = 9.0
const FADE: float = 0.4
const INK: Color = Color(0, 0, 0, 0.8)

var game: Game


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


## Where to draw something at this place relative to the camera, in a view this tall in radians.
## Returns x, y, and 1 if it's in view or 0 if it had to be moved to the edge.
static func spot(local: Vector3, view: Vector2, height_angle: float) -> Vector3:
	var middle: Vector2 = view / 2.0
	var scale_by: float = middle.y / tan(height_angle / 2.0)
	var away: Vector2 = Vector2(local.x, -local.y) * scale_by
	var room: Vector2 = middle - Vector2.ONE * MARGIN
	if local.z < 0.0:
		away /= -local.z
		if absf(away.x) <= room.x and absf(away.y) <= room.y:
			return Vector3(middle.x + away.x, middle.y + away.y, 1.0)
	if away.length() < 0.001:
		# Straight behind: either way around will do.
		away = Vector2.RIGHT
	away *= minf(room.x / maxf(absf(away.x), 0.001), room.y / maxf(absf(away.y), 0.001))
	return Vector3(middle.x + away.x, middle.y + away.y, 0.0)


func _draw() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if game.player == null or camera == null:
		return
	for marker: Marker in game.markers.all.values():
		var world: Vector3 = marker.world()
		var found: Vector3 = spot(camera.global_transform.affine_inverse() * world, size, deg_to_rad(camera.fov))
		var fade: float = clampf(minf(marker.left, marker.age + 0.1) / FADE, 0.0, 1.0)
		var meters: int = roundi(world.distance_to(game.player.motor.world_position()))
		_draw_one(marker, Vector2(found.x, found.y), found.z > 0.0, meters, fade)


func _draw_one(marker: Marker, at: Vector2, in_view: bool, meters: int, fade: float) -> void:
	var color: Color = Color(marker.color, fade)
	var ink: Color = Color(INK, INK.a * fade)
	for layer: Array in [[SIZE + 4.0, ink], [SIZE, color]]:
		var r: float = layer[0]
		var shape: PackedVector2Array = [Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0)]
		if not in_view:
			# Longer on the side to turn to.
			shape = [Vector2(r * 1.9, 0), Vector2(-r * 0.7, r), Vector2(-r * 0.7, -r)]
		draw_colored_polygon(Transform2D(0.0 if in_view else (at - size / 2.0).angle(), at) * shape, layer[1])
	# Never off the top.
	var up: bool = at.y > size.y * 0.25
	_write(marker.title, at + Vector2(0, -36 if up else 34), 22, Color(1, 1, 1, fade), ink)
	var note: String = "%d m" % meters if marker.by == "" else "%s, %d m" % [marker.by, meters]
	_write(note, at + Vector2(0, -18 if up else 52), 14, color.lerp(Color(1, 1, 1, fade), 0.5), ink)


func _write(words: String, at: Vector2, font_size: int, color: Color, ink: Color) -> void:
	var font: Font = get_theme_default_font()
	var wide: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var from: Vector2 = Vector2(clampf(at.x - wide / 2.0, 8.0, maxf(size.x - wide - 8.0, 8.0)), at.y)
	draw_string_outline(font, from, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, ink)
	draw_string(font, from, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
