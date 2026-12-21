class_name ItemIcons
extends Node
## Pictures of items, taken of their own models while the game runs. New items need no drawing.

const SIZE: int = 96

var _views: Dictionary[StringName, SubViewport] = {}


func icon(kind: StringName) -> Texture2D:
	if not _views.has(kind):
		_views[kind] = _photograph(ItemCatalog.kind(kind))
		add_child(_views[kind])
	return _views[kind].get_texture()


func _photograph(kind: ItemKind) -> SubViewport:
	var view: SubViewport = SubViewport.new()
	view.size = Vector2i(SIZE, SIZE)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var model: Node3D = VoxelModels.create(kind.model)
	view.add_child(model)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, -0.5, 0.0)
	view.add_child(sun)
	var bounds: AABB = _bounds(model)
	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = bounds.size.length() * 0.95
	camera.basis = Basis.from_euler(Vector3(deg_to_rad(-38), deg_to_rad(30), 0))
	camera.position = bounds.get_center() + camera.basis.z * 4.0
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color.WHITE
	camera.environment.ambient_light_energy = 0.55
	view.add_child(camera)
	return view


func _bounds(model: Node3D) -> AABB:
	var parts: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		parts.append(model)
	var total: AABB = AABB()
	for part: Node in parts:
		var box: AABB = (part as MeshInstance3D).get_aabb()
		total = box if total.size == Vector3.ZERO else total.merge(box)
	return total
