class_name ChunkStreamer
extends Node3D
## Keeps land loaded around any number of places at once, however far apart they are.
## Chunks are built on other threads, nearest first, then added a few at a time so the game stays smooth.

## A chunk was added, or replaced after a change.
signal chunk_shown(chunk: Vector2i)
## A chunk was taken away, for good or to be replaced right after.
signal chunk_dropped(chunk: Vector2i)
## The ground of a loaded chunk became solid, or stopped being solid.
signal chunk_solid_changed(chunk: Vector2i)

## tools/shot.py waits until nothing is in this group.
const LOADING_GROUP: StringName = &"loading"
const SHOWN_PER_FRAME: int = 2
const MOST_JOBS: int = 6
## Chunks are dropped this much further out than they're loaded, so walking along an edge doesn't
## load and drop the same ones over and over.
const SLACK: int = 1
## A place is ready when the ground this far around it is solid.
const FOOTING: float = 1.0


class Loaded:
	var chunk: Vector2i
	var geometry: ChunkGeometry
	var drawn: MeshInstance3D
	## Null while no anchor is close.
	var body: StaticBody3D = null


class Job:
	var task: int
	var geometry: ChunkGeometry = null

	func run(data: TerrainData, chunk: Vector2i) -> void:
		geometry = ChunkMesher.build(data, chunk)
		geometry.props = PropGround.props(data, chunk)


## Goes up whenever a chunk is shown or dropped.
var changes: int = 0

var _terrain: TerrainData
## A copy for the threads, which nobody changes. Null when out of date.
var _copy: TerrainData = null
var _draw: int = int(Tuning.number("world.draw_chunks"))
var _solid: int = int(Tuning.number("world.solid_chunks"))
## Every chunk within reach of an anchor's chunk, as offsets, nearest first.
var _offsets: Array[Vector2i] = []
## Chunks with an anchor in them.
var _anchors: Dictionary[Vector2i, bool] = {}
## Chunks in reach, to the squared distance in chunks from the nearest anchor.
var _reach: Dictionary[Vector2i, int] = {}
## Chunks still to build, furthest first, because taking from the end is quick.
var _queue: Array[Vector2i] = []
## Changed since they were last built.
var _changed: Dictionary[Vector2i, bool] = {}
var _jobs: Dictionary[Vector2i, Job] = {}
var _loaded: Dictionary[Vector2i, Loaded] = {}
## Loaded chunks that need a body.
var _hollow: Array[Vector2i] = []


func _init(terrain: TerrainData) -> void:
	_terrain = terrain
	_terrain.chunk_changed.connect(_on_chunk_changed)
	var most: int = _draw + SLACK
	for x: int in range(-most, most + 1):
		for z: int in range(-most, most + 1):
			if x * x + z * z <= most * most:
				_offsets.append(Vector2i(x, z))
	_offsets.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())


## Loads land around all of these places and drops the rest. Cheap to call every frame.
func set_anchors(positions: Array[Vector3]) -> void:
	var anchors: Dictionary[Vector2i, bool] = {}
	for position_: Vector3 in positions:
		anchors[_chunk_at(position_.x, position_.z)] = true
	if anchors == _anchors:
		return
	_anchors = anchors
	_plan()


## True once a player can stand here without falling through.
func is_ready_at(place: Vector3) -> bool:
	for x: float in [-FOOTING, FOOTING]:
		for z: float in [-FOOTING, FOOTING]:
			var chunk: Vector2i = _chunk_at(place.x + x, place.z + z)
			if not _loaded.has(chunk) or _loaded[chunk].body == null:
				return false
	return true


func loaded_chunks() -> Array[Vector2i]:
	return _loaded.keys()


func has_chunk(chunk: Vector2i) -> bool:
	return _loaded.has(chunk)


func is_solid(chunk: Vector2i) -> bool:
	return _loaded.has(chunk) and _loaded[chunk].body != null


## What stands on a loaded chunk.
func props_in(chunk: Vector2i) -> Array[PropSpot]:
	return _loaded[chunk].geometry.props


func _process(_delta: float) -> void:
	_show_finished()
	_start_jobs()
	_fill_hollow()
	_mark_loading()


func _exit_tree() -> void:
	for job: Job in _jobs.values():
		WorkerThreadPool.wait_for_task_completion(job.task)
	_jobs.clear()


static func _chunk_at(x: float, z: float) -> Vector2i:
	return TerrainData.chunk_at(floori(x), floori(z))


## Works out what to load and drop. Only needed when an anchor enters another chunk.
func _plan() -> void:
	_reach.clear()
	_queue.clear()
	_hollow.clear()
	# Going outward from all anchors together reaches each chunk from its nearest one first.
	for offset: Vector2i in _offsets:
		var distance: int = offset.length_squared()
		for anchor: Vector2i in _anchors:
			var chunk: Vector2i = anchor + offset
			if _reach.has(chunk):
				continue
			_reach[chunk] = distance
			if _loaded.has(chunk):
				if distance <= _solid * _solid and _loaded[chunk].body == null:
					_hollow.append(chunk)
			elif distance <= _draw * _draw and not _jobs.has(chunk):
				_queue.append(chunk)
	_queue.reverse()
	for chunk: Vector2i in _loaded.keys():
		if not _reach.has(chunk):
			_drop(chunk)
		elif _reach[chunk] > (_solid + SLACK) * (_solid + SLACK):
			_remove_body(_loaded[chunk])
	_mark_loading()


func _on_chunk_changed(chunk: Vector2i) -> void:
	_copy = null
	if _loaded.has(chunk) or _jobs.has(chunk):
		_changed[chunk] = true


func _start_jobs() -> void:
	# Changes go first: someone is probably looking at them.
	for chunk: Vector2i in _changed.keys():
		if _jobs.size() >= MOST_JOBS:
			return
		# One that is being built waits for that to finish, then is built again.
		if not _jobs.has(chunk):
			_start_job(chunk)
	while _jobs.size() < MOST_JOBS and not _queue.is_empty():
		_start_job(_queue.pop_back())


func _start_job(chunk: Vector2i) -> void:
	if _copy == null:
		_copy = TerrainData.new(_terrain.generator)
		_copy.load_changes(_terrain.changes())
	_changed.erase(chunk)
	var job: Job = Job.new()
	job.task = WorkerThreadPool.add_task(job.run.bind(_copy, chunk), false, "Build chunk")
	_jobs[chunk] = job


func _show_finished() -> void:
	var shown: int = 0
	for chunk: Vector2i in _jobs.keys():
		if shown >= SHOWN_PER_FRAME:
			return
		var job: Job = _jobs[chunk]
		if not WorkerThreadPool.is_task_completed(job.task):
			continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		_jobs.erase(chunk)
		if _reach.has(chunk):
			_show(chunk, job.geometry)
			shown += 1
		else:
			_changed.erase(chunk)


func _show(chunk: Vector2i, geometry: ChunkGeometry) -> void:
	_drop(chunk)
	var loaded: Loaded = Loaded.new()
	loaded.chunk = chunk
	loaded.geometry = geometry
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, geometry.arrays)
	mesh.surface_set_material(0, VoxelModels.material())
	loaded.drawn = MeshInstance3D.new()
	loaded.drawn.mesh = mesh
	loaded.drawn.position = Vector3(chunk.x, 0, chunk.y) * TerrainData.CHUNK
	add_child(loaded.drawn)
	# The mesh has its own copy.
	geometry.arrays = []
	_loaded[chunk] = loaded
	changes += 1
	if _reach[chunk] <= _solid * _solid:
		_add_body(loaded)
	chunk_shown.emit(chunk)


func _fill_hollow() -> void:
	for i: int in mini(SHOWN_PER_FRAME, _hollow.size()):
		var chunk: Vector2i = _hollow.pop_front()
		if _loaded.has(chunk) and _loaded[chunk].body == null:
			_add_body(_loaded[chunk])


func _add_body(loaded: Loaded) -> void:
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.set_faces(loaded.geometry.faces)
	var holder: CollisionShape3D = CollisionShape3D.new()
	holder.shape = shape
	loaded.body = StaticBody3D.new()
	loaded.body.add_child(holder)
	loaded.drawn.add_child(loaded.body)
	chunk_solid_changed.emit(loaded.chunk)


func _remove_body(loaded: Loaded) -> void:
	if loaded.body != null:
		loaded.body.queue_free()
		loaded.body = null
		chunk_solid_changed.emit(loaded.chunk)


func _drop(chunk: Vector2i) -> void:
	if _loaded.has(chunk):
		_loaded[chunk].drawn.queue_free()
		_loaded.erase(chunk)
		chunk_dropped.emit(chunk)
		changes += 1


func _mark_loading() -> void:
	var busy: bool = not (_queue.is_empty() and _jobs.is_empty() and _changed.is_empty() and _hollow.is_empty())
	if busy and not is_in_group(LOADING_GROUP):
		add_to_group(LOADING_GROUP)
	elif not busy and is_in_group(LOADING_GROUP):
		remove_from_group(LOADING_GROUP)
