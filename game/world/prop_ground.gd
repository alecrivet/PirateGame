class_name PropGround
extends RefCounted
## Stands the generated props on the land as it is now, after any digging. Safe on any thread, like ChunkMesher.


## Everything in a chunk, in the generator's order: a prop's chunk and place in this list are its permanent name.
## A prop goes down with the ground dug from under it, and up with ground raised under it, so it never floats
## and everyone sees it in the same place, whenever they arrived.
static func props(data: TerrainData, chunk: Vector2i) -> Array[PropSpot]:
	var spots: Array[PropSpot] = data.generator.props(chunk)
	for spot: PropSpot in spots:
		var at: Vector3 = spot.transform.origin
		spot.transform.origin.y = _level(data, floori(at.x), floori(at.z), PropCatalog.kind(spot.kind).wide)
	return spots


## Only the columns straight beside it count, because a chunk is rebuilt when those change, but not diagonal ones.
static func _level(data: TerrainData, x: int, z: int, wide: bool) -> int:
	var lowest: int = data.height(x, z)
	if wide:
		for side: Vector2i in TerrainData.SIDES:
			lowest = mini(lowest, data.height(x + side.x, z + side.y))
	return lowest
