class_name VoxelModels
extends RefCounted
## Loads models made by art/. Their colors are stored in the corners of each face, not in textures.

static var _material: StandardMaterial3D = null


static func create(title: StringName) -> Node3D:
	var model: Node3D = (load("res://assets/models/%s.glb" % title) as PackedScene).instantiate()
	paint(model, material())
	return model


## For drawing many at once. Null if the model has more than one part.
static func mesh(title: StringName) -> Mesh:
	var model: Node3D = create(title)
	var found: Mesh = null
	if model is MeshInstance3D and model.get_child_count() == 0:
		found = (model as MeshInstance3D).mesh
	model.free()
	return found


static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.roughness = 1.0
		_material.metallic_specular = 0.1
	return _material


static func paint(model: Node3D, with: Material) -> void:
	if model is MeshInstance3D:
		(model as MeshInstance3D).material_override = with
	for part: Node in model.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).material_override = with
