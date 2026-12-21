class_name FarIslandMesher
extends RefCounted
## Builds one whole island out of large blocks, to be seen from far away. Safe on any thread.

## Blocks reach this far under the sea, so waves never show a gap.
const UNDER: int = -2
## Meters down per meter along where the ground shows as rock, about as steep as where the real blocks do.
const STEEP: float = 1.2


## Measured from the corner of the island's first chunk, at sea level. See corner().
static func build(land: IslandGenerator, island: Island, block: int) -> Array:
	var from: Vector2i = corner(island)
	var wide: int = ceili((island.center.y + island.radius - from.y) / TerrainData.CHUNK)
	wide = maxi(wide, ceili((island.center.x + island.radius - from.x) / TerrainData.CHUNK)) * TerrainData.CHUNK / block
	# One extra all around, which is always sea.
	var row: int = wide + 2
	var heights: PackedInt32Array = []
	heights.resize(row * row)
	heights.fill(UNDER)
	for z: int in wide:
		for x: int in wide:
			var column: Vector2i = from + Vector2i(x, z) * block + Vector2i.ONE * (block / 2)
			if island.away(column) < 0.0:
				var height: int = land.height(column.x, column.y)
				heights[(z + 1) * row + x + 1] = height if height > 0 else UNDER
	var mesh: ChunkMesher = ChunkMesher.new()
	var chunk: int = TerrainData.CHUNK / block
	for z: int in wide:
		for x: int in wide:
			var at: int = (z + 1) * row + x + 1
			var height: int = heights[at]
			if height == UNDER:
				continue
			var column: Vector2i = from + Vector2i(x, z) * block + Vector2i.ONE * (block / 2)
			var lowest: int = height
			for side: Vector2i in TerrainData.SIDES:
				if height - heights[at + side.y * row + side.x] > block * STEEP:
					lowest = height - 2
			var colors: Array[Color] = land.colors(column.x, column.y, land.surface_from(column.x, column.y, height, lowest))
			var top: Color = ChunkMesher.shaded(colors[0].srgb_to_linear(), Vector3i(column.x, height, column.y))
			mesh.add_side(ChunkMesher.TOP, Vector3(x * block, height, z * block), Vector3.UP, top, Vector3(block, 1, block))
			for i: int in 4:
				var side: Vector2i = TerrainData.SIDES[i]
				var next: int = heights[at + side.y * row + side.x]
				# The real blocks next door may be lower than this guess at them, so cover the whole side there.
				if (Vector2i(x + side.x, z + side.y) / chunk != Vector2i(x, z) / chunk
						or x + side.x < 0 or z + side.y < 0):
					next = UNDER
				if next >= height:
					continue
				# A side this low is really a slope, which shows more tops than sides.
				var color: Color = top
				if height - next > block and next != UNDER:
					color = ChunkMesher.shaded(colors[1].srgb_to_linear(), Vector3i(column.x, next, column.y))
				mesh.add_side(ChunkMesher.WALLS[i], Vector3(x * block, next, z * block), Vector3(side.x, 0, side.y),
						color, Vector3(block, height - next, block))
	return mesh.finish().arrays


## Where build() measures from: the corner of a chunk, so that blocks and chunks line up.
static func corner(island: Island) -> Vector2i:
	var low: Vector2 = island.center - Vector2.ONE * island.radius
	return TerrainData.chunk_at(floori(low.x), floori(low.y)) * TerrainData.CHUNK
