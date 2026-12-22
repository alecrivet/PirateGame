class_name IslandProps
extends Node3D
## The palms, rocks and cargo on the islands. They come, go and turn solid together with the ground they stand on.
## Which props there are and where follows from the seed and the dug ground, so nothing about them is sent.

var _streamer: ChunkStreamer
## Everyone's feet, in the world.
var _people: Array[Vector3] = []
var _wanted: bool = true
var _groups: Dictionary[Vector2i, PropGroup] = {}
## (chunk x, chunk z, place in the chunk's list) of props that aren't there anymore.
var _hidden: Dictionary[Vector3i, bool] = {}


func _init(streamer: ChunkStreamer) -> void:
	# Finds any mistake in the data now, and has it ready before other threads need it.
	for island: IslandKind in IslandCatalog.main().kinds.values():
		for prop: IslandProp in island.props:
			PropCatalog.kind(prop.model)
	for model: StringName in IslandGenerator.CARGO.values():
		PropCatalog.kind(model)
	_streamer = streamer
	_streamer.chunk_shown.connect(_show)
	_streamer.chunk_dropped.connect(_drop)
	_streamer.chunk_solid_changed.connect(_match_ground)


## Switches all of them on or off.
func set_wanted(wanted: bool) -> void:
	if wanted == _wanted:
		return
	_wanted = wanted
	for chunk: Vector2i in _streamer.loaded_chunks():
		_show(chunk)


## Where everyone is, so that nothing turns solid around them. Cheap to call every frame.
func set_people(people: Array[Vector3]) -> void:
	_people = people
	for group: PropGroup in _groups.values():
		group.let_out(people)


## Takes one prop away, or puts it back, also in land that isn't loaded. This only changes what this PC shows:
## whoever fells a palm has to tell the others, and whoever joins later.
func set_prop_hidden(chunk: Vector2i, index: int, hidden: bool) -> void:
	var id: Vector3i = Vector3i(chunk.x, chunk.y, index)
	if hidden == _hidden.has(id):
		return
	if hidden:
		_hidden[id] = true
	else:
		_hidden.erase(id)
	if _streamer.has_chunk(chunk):
		_show(chunk)


## For when the land is about to be made from another seed: hidden props are named by their place in the old one.
func forget_hidden() -> void:
	_hidden.clear()


func is_prop_hidden(chunk: Vector2i, index: int) -> bool:
	return _hidden.has(Vector3i(chunk.x, chunk.y, index))


## Also when the ground changed.
func _show(chunk: Vector2i) -> void:
	_drop(chunk)
	if not _wanted:
		return
	var all: Array[PropSpot] = _streamer.props_in(chunk)
	var spots: Array[PropSpot] = []
	for i: int in all.size():
		if not is_prop_hidden(chunk, i):
			spots.append(all[i])
	if spots.is_empty():
		return
	_groups[chunk] = PropGroup.new(spots, Vector3(chunk.x, 0, chunk.y) * TerrainData.CHUNK)
	add_child(_groups[chunk])
	_match_ground(chunk)


func _drop(chunk: Vector2i) -> void:
	if _groups.has(chunk):
		_groups[chunk].queue_free()
		_groups.erase(chunk)


func _match_ground(chunk: Vector2i) -> void:
	if _groups.has(chunk):
		_groups[chunk].set_solid(_streamer.is_solid(chunk), _people)
