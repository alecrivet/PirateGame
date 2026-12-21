class_name TerrainData
extends RefCounted
## The generated land plus every column players have changed.
## To read it on another thread, give that thread its own copy().

## Sent for each chunk that looks different now: the changed column's own chunk first, then any
## neighbor it borders, because the walls between two chunks depend on both.
signal chunk_changed(chunk: Vector2i)

## Columns along each side of a chunk.
const CHUNK := 32
const SIDES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]

var generator: IslandGenerator

var _limit: int = int(Tuning.number("world.max_height_change"))
## Column to (height, surface).
var _changes: Dictionary[Vector2i, Vector2i] = {}


func _init(land: IslandGenerator) -> void:
	generator = land


## The chunk a column is in. Column (x, z) covers x to x + 1 and z to z + 1.
static func chunk_at(x: int, z: int) -> Vector2i:
	return Vector2i(floori(x / float(CHUNK)), floori(z / float(CHUNK)))


## The top of a column.
func height(x: int, z: int) -> int:
	var column: Vector2i = Vector2i(x, z)
	return _changes[column].x if _changes.has(column) else generator.height(x, z)


func surface(x: int, z: int) -> int:
	var column: Vector2i = Vector2i(x, z)
	return _changes[column].y if _changes.has(column) else generator.surface(x, z)


## A column's height and surface if players changed it, or else what is passed in.
func changed(column: Vector2i, otherwise: Vector2i) -> Vector2i:
	return _changes.get(column, otherwise)


## Returns false, changing nothing, if this is too far from the original height or not a real surface.
func set_column(x: int, z: int, new_height: int, new_surface: int) -> bool:
	if not _is_allowed(x, z, new_height, new_surface):
		return false
	if new_height == height(x, z) and new_surface == surface(x, z):
		return true
	var column: Vector2i = Vector2i(x, z)
	if new_height == generator.height(x, z) and new_surface == generator.surface(x, z):
		_changes.erase(column)
	else:
		_changes[column] = Vector2i(new_height, new_surface)
	for chunk: Vector2i in _chunks_showing(column):
		chunk_changed.emit(chunk)
	return true


## Whether players have changed this column. Grass doesn't grow on it then.
func is_changed(x: int, z: int) -> bool:
	return _changes.has(Vector2i(x, z))


## The same land, unaffected by later changes to this one.
func copy() -> TerrainData:
	var same: TerrainData = TerrainData.new(generator)
	same._changes = _changes.duplicate()
	return same


## A copy of every changed column, as (x, z) to (height, surface).
func changes() -> Dictionary[Vector2i, Vector2i]:
	return _changes.duplicate()


## Replaces all changes. Ones that set_column would refuse are left out.
func load_changes(saved: Dictionary[Vector2i, Vector2i]) -> void:
	var redraw: Dictionary[Vector2i, bool] = {}
	for column: Vector2i in _changes:
		for chunk: Vector2i in _chunks_showing(column):
			redraw[chunk] = true
	_changes.clear()
	for column: Vector2i in saved:
		var change: Vector2i = saved[column]
		if _is_allowed(column.x, column.y, change.x, change.y):
			_changes[column] = change
			for chunk: Vector2i in _chunks_showing(column):
				redraw[chunk] = true
	for chunk: Vector2i in redraw:
		chunk_changed.emit(chunk)


func _is_allowed(x: int, z: int, new_height: int, new_surface: int) -> bool:
	return (new_surface >= 0 and new_surface < IslandGenerator.Surface.size()
			and absi(new_height - generator.height(x, z)) <= _limit)


func _chunks_showing(column: Vector2i) -> Array[Vector2i]:
	var chunks: Array[Vector2i] = [chunk_at(column.x, column.y)]
	for side: Vector2i in SIDES:
		var chunk: Vector2i = chunk_at(column.x + side.x, column.y + side.y)
		if chunk != chunks[0]:
			chunks.append(chunk)
	return chunks
