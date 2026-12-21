class_name FarIslands
extends Node3D
## Draws whole islands in large blocks out to the horizon, around the current camera.
## Wherever ChunkStreamer has the real blocks, the shader leaves these out.
## They show the land as the seed made it: what players dig or build appears once they're close.

const SHADER: Shader = preload("res://world/far_land.gdshader")
const MOST_JOBS: int = 2
## Chunks across the picture that tells the shader where the real blocks are.
const PICTURE: int = 64
## Islands are dropped this much further out than they're drawn.
const SLACK: float = 1.1


class Job:
	var task: int
	var arrays: Array = []

	func run(land: IslandGenerator, island: Island, block: int) -> void:
		arrays = FarIslandMesher.build(land, island, block)


var _land: IslandGenerator
var _streamer: ChunkStreamer
var _material: ShaderMaterial = ShaderMaterial.new()
var _jobs: Dictionary[Island, Job] = {}
var _drawn: Dictionary[Island, MeshInstance3D] = {}
var _picture: Image = Image.create_empty(PICTURE, PICTURE, false, Image.FORMAT_R8)
var _texture: ImageTexture
var _middle: Vector2i = Vector2i.MAX
## The streamer's count when the picture was made.
var _seen: int = -1


func _init(land: IslandGenerator, streamer: ChunkStreamer) -> void:
	_land = land
	_streamer = streamer
	_texture = ImageTexture.create_from_image(_picture)
	_material.shader = SHADER
	_material.set_shader_parameter(&"near_chunks", _texture)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		show_from(Vector2(camera.global_position.x, camera.global_position.z))


func _exit_tree() -> void:
	for job: Job in _jobs.values():
		WorkerThreadPool.wait_for_task_completion(job.task)
	_jobs.clear()


## Draws what can be seen from here. Call every frame: islands appear a few at a time.
func show_from(eye: Vector2) -> void:
	var distance: float = Tuning.number("world.far_distance")
	_finish_jobs()
	for island: Island in _drawn.keys():
		if island.away(eye) > distance * SLACK:
			_drawn[island].queue_free()
			_drawn.erase(island)
	var waiting: bool = false
	# The land around the player comes first.
	var most: int = 1 if _streamer.is_in_group(ChunkStreamer.LOADING_GROUP) else MOST_JOBS
	for island: Island in _land.map.near(eye, distance):
		if _drawn.has(island) or _jobs.has(island):
			continue
		if _jobs.size() >= most:
			waiting = true
			break
		var job: Job = Job.new()
		job.task = WorkerThreadPool.add_task(
				job.run.bind(_land, island, int(Tuning.number("world.far_block"))), false, "Build far island")
		_jobs[island] = job
	_leave_room(TerrainData.chunk_at(floori(eye.x), floori(eye.y)))
	var busy: bool = waiting or not _jobs.is_empty()
	if busy and not is_in_group(ChunkStreamer.LOADING_GROUP):
		add_to_group(ChunkStreamer.LOADING_GROUP)
	elif not busy and is_in_group(ChunkStreamer.LOADING_GROUP):
		remove_from_group(ChunkStreamer.LOADING_GROUP)


func drawn_islands() -> Array[Island]:
	return _drawn.keys()


## Whether the shader leaves out this chunk, because its real blocks are drawn.
func leaves_out(chunk: Vector2i) -> bool:
	var away: Vector2i = (chunk - _middle).abs()
	return maxi(away.x, away.y) < PICTURE / 2 and _picture.get_pixelv(_pixel(chunk)).r > 0.5


func _finish_jobs() -> void:
	for island: Island in _jobs.keys():
		var job: Job = _jobs[island]
		if not WorkerThreadPool.is_task_completed(job.task):
			continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		_jobs.erase(island)
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, job.arrays)
		mesh.surface_set_material(0, _material)
		var drawn: MeshInstance3D = MeshInstance3D.new()
		drawn.mesh = mesh
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var corner: Vector2i = FarIslandMesher.corner(island)
		drawn.position = Vector3(corner.x, 0, corner.y)
		add_child(drawn)
		_drawn[island] = drawn


## Tells the shader where the real blocks are, whenever that changes. Chunks around a friend far away
## are too far from this camera to be in the picture.
func _leave_room(middle: Vector2i) -> void:
	if middle == _middle and _streamer.changes == _seen:
		return
	_middle = middle
	_seen = _streamer.changes
	_picture.fill(Color.BLACK)
	for chunk: Vector2i in _streamer.loaded_chunks():
		var away: Vector2i = (chunk - middle).abs()
		if maxi(away.x, away.y) < PICTURE / 2:
			_picture.set_pixelv(_pixel(chunk), Color.WHITE)
	_texture.update(_picture)
	_material.set_shader_parameter(&"middle", Vector2(middle))


static func _pixel(chunk: Vector2i) -> Vector2i:
	return Vector2i(posmod(chunk.x, PICTURE), posmod(chunk.y, PICTURE))
