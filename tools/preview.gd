extends SceneTree
## Draws each model from four angles onto one sheet. Run it with tools/preview.py.
## Arguments after "--": models folder, output folder, then model names.

## Turn and tilt of each camera, in degrees. Zero looks at the model's front.
const VIEWS: Array[Vector2] = [Vector2(-35, 15), Vector2(145, 20), Vector2(0, 5), Vector2(20, 45)]
const SHIP_VIEWS: Array[Vector2] = [Vector2(-35, 12), Vector2(145, 20), Vector2(90, 3), Vector2(30, 50)]
## Extra sheets that look at details: pairs of camera position and target.
const CLOSE_UPS: Dictionary[String, Array] = {
	"sloop": [
		[Vector3(1.6, 3.2, -0.6), Vector3(0, 2.3, 3.2)], [Vector3(-4.5, 3.5, 11), Vector3(0, 1, 6)],
		[Vector3(5.5, 3.0, -10.5), Vector3(0.8, 1.2, -5)], [Vector3(-7.5, 3.5, 1.5), Vector3(0, 1.8, 0)],
	],
}
const CELL: Vector2i = Vector2i(640, 480)
const FIELD_OF_VIEW: float = 35.0


func _initialize() -> void:
	_draw_all.call_deferred()


func _draw_all() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)
	root.add_child(grid)
	var stage: Node3D = Node3D.new()
	var cameras: Array[Camera3D] = []
	var world: World3D = World3D.new()
	for i: int in VIEWS.size():
		var holder: SubViewportContainer = SubViewportContainer.new()
		var view: SubViewport = SubViewport.new()
		view.size = CELL
		view.msaa_3d = Viewport.MSAA_4X
		view.world_3d = world
		holder.add_child(view)
		grid.add_child(holder)
		if i == 0:
			view.add_child(stage)
		var camera: Camera3D = Camera3D.new()
		camera.fov = FIELD_OF_VIEW
		view.add_child(camera)
		cameras.append(camera)
	_add_light(stage)
	for model_name: String in args.slice(2):
		var shown: Node3D = Node3D.new()
		stage.add_child(shown)
		var model: Node3D = _load_model(args[0].path_join(model_name + ".glb"))
		shown.add_child(model)
		var area: AABB = _bounds(model)
		if model_name != "pirate":
			var pirate: Node3D = _load_model(args[0].path_join("pirate.glb"))
			shown.add_child(pirate)
			if model_name == "sloop":
				pirate.position = Vector3(0, 1.5, 3.9)
			elif model_name == "dock":
				pirate.position = Vector3(0, 0, -12)
			else:
				pirate.position = Vector3(area.end.x + 0.6, 0, 0)
				area = area.merge(AABB(pirate.position - Vector3(0.4, 0, 0.4), Vector3(0.8, 1.8, 0.8)))
		_aim(cameras, area, SHIP_VIEWS if model_name == "sloop" else VIEWS)
		await _save(args[1].path_join(model_name + ".png"))
		if CLOSE_UPS.has(model_name):
			for i: int in cameras.size():
				cameras[i].look_at_from_position(CLOSE_UPS[model_name][i][0], CLOSE_UPS[model_name][i][1])
			await _save(args[1].path_join(model_name + "_close.png"))
		shown.free()
	quit()


func _save(path: String) -> void:
	for frame: int in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	if picture.save_png(path) != OK:
		printerr("ERROR: could not save " + path)


func _add_light(stage: Node3D) -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -150, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	stage.add_child(sun)
	var surroundings: WorldEnvironment = WorldEnvironment.new()
	var look: Environment = Environment.new()
	look.background_mode = Environment.BG_COLOR
	look.background_color = Color(0.55, 0.6, 0.64)
	look.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	look.ambient_light_color = Color(0.8, 0.88, 1.0)
	look.ambient_light_energy = 0.55
	surroundings.environment = look
	stage.add_child(surroundings)


func _load_model(path: String) -> Node3D:
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var error: Error = document.append_from_file(path, state)
	assert(error == OK, "could not read " + path)
	var model: Node3D = document.generate_scene(state) as Node3D
	for node: Node in _meshes(model):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for i: int in mesh.get_surface_count():
			(mesh.surface_get_material(i) as BaseMaterial3D).vertex_color_use_as_albedo = true
	return model


func _meshes(model: Node3D) -> Array[Node]:
	var found: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:  # a model with a single part is its own root
		found.append(model)
	return found


func _bounds(model: Node3D) -> AABB:
	var area: AABB = AABB()
	for node: Node in _meshes(model):
		var piece: MeshInstance3D = node as MeshInstance3D
		var place: Transform3D = Transform3D.IDENTITY
		var above: Node = piece
		while above != model:
			place = (above as Node3D).transform * place
			above = above.get_parent()
		var box: AABB = place * piece.get_aabb()
		area = box if area.size == Vector3.ZERO else area.merge(box)
	return area


func _aim(cameras: Array[Camera3D], area: AABB, views: Array[Vector2]) -> void:
	for i: int in cameras.size():
		var turn: Basis = Basis.from_euler(Vector3(-deg_to_rad(views[i].y), deg_to_rad(views[i].x + 180), 0))
		var aspect: float = float(CELL.x) / CELL.y
		var slope: float = tan(deg_to_rad(FIELD_OF_VIEW / 2))
		var away: float = 0.0
		for corner: int in 8:
			var spot: Vector3 = turn.inverse() * (area.get_endpoint(corner) - area.get_center())
			away = maxf(away, spot.z + maxf(absf(spot.y), absf(spot.x) / aspect) / slope)
		cameras[i].transform = Transform3D(turn, area.get_center() + turn.z * away * 1.04)
