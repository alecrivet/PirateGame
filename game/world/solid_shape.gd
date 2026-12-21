class_name SolidShape
extends RefCounted
## Where one kind of prop is solid: a few boxes that match its model, written by art/build.py.

var boxes: Array[AABB] = []
## Nothing solid is further than this from the middle, seen from above.
var radius: float = 0.0

## Width of one cell of the map of tops.
var _cell: float
var _area: Rect2i
## Height of the highest solid thing in each cell, or -INF.
var _tops: PackedFloat32Array = []
var _solids: Array[BoxShape3D] = []


static func load_file(path: String) -> SolidShape:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var shape: SolidShape = SolidShape.new()
	shape._cell = data["voxel"]
	for box: Array in data["boxes"]:
		shape._add(AABB(Vector3(box[0], box[1], box[2]), Vector3(box[3], box[4], box[5])))
	shape._map_tops()
	return shape


## Height of the highest solid thing at a place, relative to the prop, or -INF.
func top_at(local: Vector2) -> float:
	var cell: Vector2i = Vector2i((local / _cell).floor()) - _area.position
	if cell.x < 0 or cell.y < 0 or cell.x >= _area.size.x or cell.y >= _area.size.y:
		return -INF
	return _tops[cell.y * _area.size.x + cell.x]


func add_to(body: StaticBody3D) -> void:
	for i: int in boxes.size():
		var place: int = body.create_shape_owner(body)
		body.shape_owner_set_transform(place, Transform3D(Basis.IDENTITY, boxes[i].get_center()))
		body.shape_owner_add_shape(place, _solids[i])


func _add(box: AABB) -> void:
	boxes.append(box)
	var solid: BoxShape3D = BoxShape3D.new()
	solid.size = box.size
	_solids.append(solid)
	var far: Vector3 = box.position.abs().max(box.end.abs())
	radius = maxf(radius, Vector2(far.x, far.z).length())
	var cells: Rect2i = _cells(box)
	_area = cells if boxes.size() == 1 else _area.merge(cells)


func _cells(box: AABB) -> Rect2i:
	return Rect2i(roundi(box.position.x / _cell), roundi(box.position.z / _cell),
			roundi(box.size.x / _cell), roundi(box.size.z / _cell))


func _map_tops() -> void:
	_tops.resize(_area.size.x * _area.size.y)
	_tops.fill(-INF)
	for box: AABB in boxes:
		var cells: Rect2i = _cells(box)
		for x: int in range(cells.position.x, cells.end.x):
			for z: int in range(cells.position.y, cells.end.y):
				var at: int = (z - _area.position.y) * _area.size.x + x - _area.position.x
				_tops[at] = maxf(_tops[at], box.end.y)
