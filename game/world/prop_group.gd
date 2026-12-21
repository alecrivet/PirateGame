class_name PropGroup
extends Node3D
## Draws a handful of props that stand near each other, and makes them solid when told to.
## It only needs to know what stands where, so anything that places props can use it.

var _spots: Array[PropSpot]
var _origin: Vector3
## Null while nobody is close.
var _body: StaticBody3D = null


## The origin is a point near the props. Measuring from there keeps them steady far from the world's middle.
func _init(spots: Array[PropSpot], origin: Vector3) -> void:
	_spots = spots
	_origin = origin
	position = origin
	var places: Dictionary[StringName, Array] = {}
	for spot: PropSpot in spots:
		places.get_or_add(spot.kind, []).append(_local(spot))
	for id: StringName in places:
		_draw(PropCatalog.kind(id), places[id])


func is_solid() -> bool:
	return _body != null


func set_solid(solid: bool) -> void:
	if solid == is_solid():
		return
	if not solid:
		_body.queue_free()
		_body = null
		return
	_body = StaticBody3D.new()
	for spot: PropSpot in _spots:
		for part: PropKind.Part in PropCatalog.kind(spot.kind).solid:
			var holder: int = _body.create_shape_owner(_body)
			_body.shape_owner_add_shape(holder, part.shape)
			_body.shape_owner_set_transform(holder, _local(spot) * Transform3D(Basis.IDENTITY, part.middle))
	add_child(_body)


func _local(spot: PropSpot) -> Transform3D:
	return Transform3D(spot.transform.basis, spot.transform.origin - _origin)


## All of one kind in one go, however many there are.
func _draw(kind: PropKind, places: Array) -> void:
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = kind.mesh
	many.instance_count = places.size()
	for i: int in places.size():
		many.set_instance_transform(i, places[i])
	var shown: MultiMeshInstance3D = MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.material_override = VoxelModels.material()
	add_child(shown)
