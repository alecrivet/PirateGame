class_name SeaPropStreamer
extends Node3D
## Draws what stands in the sea around the camera, and makes it solid around everyone, however far apart they are.
## Every PC works it out from the seed, so nothing is sent.

## tools/shot.py waits until nothing is in this group.
const LOADING_GROUP: StringName = &"loading"
## Tiles along each side of a patch. A patch is drawn, and fades with distance, as one.
const PATCH: int = 4
const PATCH_WIDTH: float = PATCH * SeaProps.TILE
## Meters from the camera to where a patch starts to fade, and to where it's gone.
const FADES_FROM: float = 600.0
const GONE_AT: float = 700.0
## Solid this far around everyone, and dropped a little further out.
const SOLID: float = 48.0
const SLACK: float = 16.0
## Everyone counts as being in the middle of a square this wide, so standing still costs nothing.
const STEP: float = 8.0
## A place is ready when everything this close to it is solid.
const FOOTING: float = 1.0
const NOWHERE: Vector2i = Vector2i.MAX

var _props: SeaProps
var _meshes: Dictionary[StringName, Mesh] = {}
## The patch the camera is in.
var _middle: Vector2i = NOWHERE
## Every patch that can be in sight, as offsets, nearest first.
var _offsets: Array[Vector2i] = []
var _patches: Dictionary[Vector2i, Node3D] = {}
## Patches still to draw, furthest first, because taking from the end is quick.
var _queue: Array[Vector2i] = []
var _anchors: Dictionary[Vector2i, bool] = {}
var _bodies: Dictionary[SeaProp, StaticBody3D] = {}


func _init(props: SeaProps) -> void:
	_props = props
	# The camera and the props can each be half a patch from the middle of theirs.
	var most: int = ceili(GONE_AT / PATCH_WIDTH + sqrt(2.0))
	for x: int in range(-most, most + 1):
		for z: int in range(-most, most + 1):
			if x * x + z * z <= most * most:
				_offsets.append(Vector2i(x, z))
	_offsets.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())


## Makes everything around all of these places solid, and drops the rest. Cheap to call every frame.
func set_anchors(positions: Array[Vector3]) -> void:
	var anchors: Dictionary[Vector2i, bool] = {}
	for place: Vector3 in positions:
		anchors[Vector2i((Vector2(place.x, place.z) / STEP).floor())] = true
	if anchors == _anchors:
		return
	_anchors = anchors
	var keep: Dictionary[SeaProp, bool] = {}
	for anchor: Vector2i in anchors:
		var middle: Vector2 = (Vector2(anchor) + Vector2(0.5, 0.5)) * STEP
		for prop: SeaProp in _props.near(middle, SOLID):
			if not _bodies.has(prop):
				_add_body(prop)
		for prop: SeaProp in _props.near(middle, SOLID + SLACK):
			keep[prop] = true
	for prop: SeaProp in _bodies.keys():
		if not keep.has(prop):
			_bodies[prop].queue_free()
			_bodies.erase(prop)


## True once a player can stand here without falling through.
func is_ready_at(place: Vector3) -> bool:
	return _props.near(Vector2(place.x, place.z), FOOTING).all(func(prop: SeaProp) -> bool: return _bodies.has(prop))


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye: Vector3 = camera.global_position
	var here: Vector2i = Vector2i((Vector2(eye.x, eye.z) / PATCH_WIDTH).floor())
	if here != _middle:
		_middle = here
		_plan()
	if not _queue.is_empty():
		_draw(_queue.pop_back())
	if _queue.is_empty():
		remove_from_group(LOADING_GROUP)


func _plan() -> void:
	var wanted: Dictionary[Vector2i, bool] = {}
	_queue.clear()
	for offset: Vector2i in _offsets:
		wanted[_middle + offset] = true
		if not _patches.has(_middle + offset):
			_queue.append(_middle + offset)
	_queue.reverse()
	for patch: Vector2i in _patches.keys():
		if not wanted.has(patch):
			_patches[patch].queue_free()
			_patches.erase(patch)
	add_to_group(LOADING_GROUP)


func _draw(patch: Vector2i) -> void:
	var holder: Node3D = Node3D.new()
	holder.position = Vector3(patch.x + 0.5, 0.0, patch.y + 0.5) * PATCH_WIDTH
	var kinds: Dictionary[StringName, Array] = {}
	for x: int in PATCH:
		for z: int in PATCH:
			var tile: Vector2i = patch * PATCH + Vector2i(x, z)
			for prop: SeaProp in _props.in_tile(tile):
				# Others only reach into this tile, and belong to the one their middle is in.
				if SeaProps.tile_at(prop.position) == tile:
					kinds.get_or_add(prop.kind, []).append(prop.transform().translated(-holder.position))
	for kind: StringName in kinds:
		var many: MultiMesh = MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = _mesh(kind)
		many.instance_count = kinds[kind].size()
		for i: int in many.instance_count:
			many.set_instance_transform(i, kinds[kind][i])
		var shown: MultiMeshInstance3D = MultiMeshInstance3D.new()
		shown.multimesh = many
		shown.material_override = VoxelModels.material()
		shown.visibility_range_end = (FADES_FROM + GONE_AT) / 2.0
		shown.visibility_range_end_margin = (GONE_AT - FADES_FROM) / 2.0
		shown.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		holder.add_child(shown)
	add_child(holder)
	_patches[patch] = holder


func _mesh(kind: StringName) -> Mesh:
	if not _meshes.has(kind):
		var model: MeshInstance3D = VoxelModels.create(kind) as MeshInstance3D
		_meshes[kind] = model.mesh
		model.free()
	return _meshes[kind]


func _add_body(prop: SeaProp) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.transform = prop.transform()
	prop.shape.add_to(body)
	add_child(body)
	_bodies[prop] = body
