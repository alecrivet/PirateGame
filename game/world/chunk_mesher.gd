class_name ChunkMesher
extends RefCounted
## Turns columns into blocks. Safe on any thread, as long as nobody changes the data meanwhile.

const CHUNK := TerrainData.CHUNK
## How much lighter or darker a block can be than its neighbors, so the grid shows.
const SHADE: float = 0.1
## Colors as seen on screen, in the order of IslandGenerator.Surface.
const TOPS: Array[Color] = [Color(0.76, 0.66, 0.45), Color(0.29, 0.46, 0.19), Color(0.43, 0.43, 0.45)]
## What is under the top block.
const BELOW: Array[Color] = [Color(0.69, 0.59, 0.39), Color(0.4, 0.29, 0.19), Color(0.38, 0.38, 0.4)]
## Corners of a wall on each of TerrainData.SIDES, clockwise from outside, starting at the bottom.
const WALLS: Array[PackedVector3Array] = [
	[Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(1, 1, 0), Vector3(1, 0, 0)],
	[Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(0, 0, 1)],
	[Vector3(0, 0, 1), Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 0, 1)],
	[Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(0, 1, 0), Vector3(0, 0, 0)],
]
const TOP: PackedVector3Array = [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1)]

var _points: PackedVector3Array = []
var _normals: PackedVector3Array = []
var _colors: PackedColorArray = []
var _order: PackedInt32Array = []
var _faces: PackedVector3Array = []


## Each chunk draws the walls of its own columns, down to the neighbor's top. That leaves no gap
## between chunks and draws nothing twice.
static func build(data: TerrainData, chunk: Vector2i) -> ChunkGeometry:
	return ChunkMesher.new()._build(data, chunk * CHUNK)


func _build(data: TerrainData, corner: Vector2i) -> ChunkGeometry:
	# Asking for a height is slow, so ask once for each column, with one extra all around.
	var wide: int = CHUNK + 2
	var heights: PackedInt32Array = []
	heights.resize(wide * wide)
	for z: int in wide:
		for x: int in wide:
			heights[z * wide + x] = data.height(corner.x + x - 1, corner.y + z - 1)
	var tops: Array[Color] = _linear(TOPS)
	var below: Array[Color] = _linear(BELOW)
	for z: int in CHUNK:
		for x: int in CHUNK:
			var at: int = (z + 1) * wide + x + 1
			var height: int = heights[at]
			var surface: int = data.surface(corner.x + x, corner.y + z)
			var top: Color = below[surface] if data.is_changed(corner.x + x, corner.y + z) else tops[surface]
			var column: Vector3i = Vector3i(corner.x + x, height, corner.y + z)
			_add_side(TOP, Vector3(x, height, z), Vector3.UP, _shaded(top, column))
			for i: int in 4:
				var side: Vector2i = TerrainData.SIDES[i]
				for y: int in range(heights[at + side.y * wide + side.x] + 1, height + 1):
					var color: Color = top if y == height else below[surface]
					_add_side(WALLS[i], Vector3(x, y - 1, z), Vector3(side.x, 0, side.y),
							_shaded(color, Vector3i(column.x, y, column.z)))
	var shape: ChunkGeometry = ChunkGeometry.new()
	shape.arrays.resize(Mesh.ARRAY_MAX)
	shape.arrays[Mesh.ARRAY_VERTEX] = _points
	shape.arrays[Mesh.ARRAY_NORMAL] = _normals
	shape.arrays[Mesh.ARRAY_COLOR] = _colors
	shape.arrays[Mesh.ARRAY_INDEX] = _order
	shape.faces = _faces
	return shape


func _add_side(corners: PackedVector3Array, at: Vector3, normal: Vector3, color: Color) -> void:
	var first: int = _points.size()
	for corner: Vector3 in corners:
		_points.append(at + corner)
		_normals.append(normal)
		_colors.append(color)
	for i: int in [0, 1, 2, 0, 2, 3]:
		_order.append(first + i)
		_faces.append(at + corners[i])


## The same block always gets the same shade, whichever chunk or side it's drawn for.
func _shaded(color: Color, block: Vector3i) -> Color:
	var amount: float = 1.0 + SHADE * ((hash(block) & 0xff) / 127.5 - 1.0)
	return Color(color.r * amount, color.g * amount, color.b * amount)


## Colors in a mesh must be linear, like those of the models.
func _linear(colors: Array[Color]) -> Array[Color]:
	var result: Array[Color] = []
	for color: Color in colors:
		result.append(color.srgb_to_linear())
	return result
