class_name ShipLayout
extends RefCounted
## The shape of a ship: where it's solid, its outline at the waterline, and where to stand to use things.
## Read from a file that art/models/sloop.py writes, so it always matches the model.

const SWIMMER_HEIGHT: float = 1.8

## What people call this kind of ship.
var title: String = ""
## Meters across.
var width: float = 0.0
var boxes: Array[AABB] = []
var outline: PackedVector2Array = []
var points: Dictionary[StringName, Vector3] = {}
var draft: float = 0.0
var deck_height: float = 0.0
## How much the hold takes. It opens at the point called "hatch".
var hold_slots: int = 0


static func load_file(path: String) -> ShipLayout:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var layout: ShipLayout = ShipLayout.new()
	layout.title = data["name"]
	layout.width = data["width"]
	layout.draft = data["draft"]
	layout.deck_height = data["deck_height"]
	layout.hold_slots = int(data["hold_slots"])
	for box: Array in data["boxes"]:
		layout.boxes.append(AABB(Vector3(box[0], box[1], box[2]), Vector3(box[3], box[4], box[5])))
	for corner: Array in data["outline"]:
		layout.outline.append(Vector2(corner[0], corner[1]))
	for title: String in data["points"]:
		var at: Array = data["points"][title]
		layout.points[StringName(title)] = Vector3(at[0], at[1], at[2])
	return layout


## Moves a swimmer (feet position, relative to the ship) out of the hull by the shortest way.
func push_outside(local: Vector3, radius: float) -> Vector3:
	if local.y >= deck_height or local.y + SWIMMER_HEIGHT <= -draft:
		return local
	var at: Vector2 = Vector2(local.x, local.z)
	var nearest: Vector2 = at
	var nearest_distance: float = INF
	for i: int in outline.size():
		var on_edge: Vector2 = Geometry2D.get_closest_point_to_segment(at, outline[i], outline[(i + 1) % outline.size()])
		if at.distance_to(on_edge) < nearest_distance:
			nearest_distance = at.distance_to(on_edge)
			nearest = on_edge
	var inside: bool = Geometry2D.is_point_in_polygon(at, outline)
	if not inside and nearest_distance >= radius:
		return local
	var away: Vector2 = (nearest - at) if inside else (at - nearest)
	if away.length() < 0.0001:
		away = at if at != Vector2.ZERO else Vector2.RIGHT
	var moved: Vector2 = nearest + away.normalized() * radius
	return Vector3(moved.x, local.y, moved.y)
