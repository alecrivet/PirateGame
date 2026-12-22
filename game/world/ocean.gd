class_name Ocean
extends Node3D
## Draws the sea around the camera, out past the horizon, as flat-topped squares of water with walls between them.
## Squares near the camera are 1 m wide. Each ring further out uses squares twice as wide as the ring inside it.
## Heights come from WaveField, worked out in ocean.gdshader.

const SHADER: Shader = preload("res://world/ocean.gdshader")
## Squares from the middle of a ring to its edge. Must be even, so rings fit inside each other.
const HALF: int = 40
const RINGS: int = 8
## Meters below sea level of a flat sheet under the waves. Graphics cards leave stray pixels open where walls meet,
## and the sheet makes those show water instead of sky.
const SHEET_DEPTH: float = 0.75
## Meters between the steps the water moves in. STEP in water.gdshaderinc must be the same.
const STEP: float = 0.125
## Room for the waves, which only the shader knows about, so Godot doesn't hide water that is on screen.
const WAVE_ROOM: float = 1.0
const SIDES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const NO_HOLE: Vector2i = Vector2i(-1, -1)
## Width in meters of the squares of the two charts of the water's colors: a sharp one for near the camera,
## and one that reaches past what a camera can see.
const NEAR_SQUARE: float = 8.0
const FAR_SQUARE: float = 32.0
## Seconds after which the net of light starts over. It's a whole number of its loops, so nobody sees it.
const MOMENTS: float = 6250.0

## Set this to make the ocean follow the game's time and the current camera by itself.
var clock: NetClock
var material: ShaderMaterial = ShaderMaterial.new()
## The biomes to show. Set this before adding the ocean to the game.
var sea: SeaBiomes = SeaBiomes.plain()
## By the names the shader has for them.
var charts: Dictionary[String, SeaChart] = {}
var under_water: UnderWater

var _rings: Array[MeshInstance3D] = []
var _sheet: MeshInstance3D = MeshInstance3D.new()
## One mesh for each place the ring inside can sit, plus NO_HOLE for the innermost ring.
var _meshes: Dictionary[Vector2i, ArrayMesh] = {}


func _init() -> void:
	# Runs after whatever moves the camera, so the water is never a frame behind.
	process_priority = 1000
	material.shader = SHADER
	for hole: Vector2i in [NO_HOLE, Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		_meshes[hole] = _build(hole)
	for ring: int in RINGS:
		_rings.append(MeshInstance3D.new())
		_rings[ring].mesh = ring_mesh(NO_HOLE if ring == 0 else Vector2i.ZERO)
		_rings[ring].scale = Vector3(square_size(ring), 1.0, square_size(ring))
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2.ONE * HALF * 2.0 * square_size(RINGS - 1)
	_sheet.mesh = plane
	for part: MeshInstance3D in _rings + [_sheet]:
		part.material_override = material
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)


func _ready() -> void:
	var colors: SeaColors = SeaColors.new(sea)
	charts = {"near": SeaChart.new(colors, NEAR_SQUARE), "far": SeaChart.new(colors, FAR_SQUARE)}
	under_water = UnderWater.new(sea)
	add_child(under_water)
	var net: LightNet = LightNet.new()
	add_child(net)
	for each: ShaderMaterial in [material, under_water.material]:
		each.set_shader_parameter(&"net_moments", net.get_texture())


func _exit_tree() -> void:
	for chart: SeaChart in charts.values():
		chart.finish()


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if clock != null and camera != null:
		show_at(clock.render_time(), camera.global_position)
		under_water.drift(camera)


## Starts drawing the colors around a place that a camera will soon be at, so nobody has to wait for them there.
func prepare(eye: Vector3) -> void:
	for chart: SeaChart in charts.values():
		chart.follow(Vector2(eye.x, eye.z))


## Draws the sea as it is at this game time, seen from this place.
func show_at(time: float, eye: Vector3) -> void:
	for each: ShaderMaterial in [material, under_water.material]:
		WaveField.apply_to(each, time)
		each.set_shader_parameter(&"moment", fmod(time, MOMENTS))
	_update_charts(eye)
	var inside: Vector2 = Vector2.ZERO
	for ring: int in RINGS:
		var place: Vector2 = ring_place(ring, eye)
		_rings[ring].position = Vector3(place.x, 0.0, place.y)
		if ring > 0:
			_rings[ring].mesh = ring_mesh(Vector2i((inside - place) / square_size(ring)))
		inside = place
	_sheet.position = Vector3(inside.x, -SHEET_DEPTH, inside.y)
	var surface: float = drawn_height(Vector2(eye.x, eye.z), time)
	under_water.show_at(eye, surface)
	# From under water it would hide the sea floor.
	_sheet.visible = not under_water.veil.visible
	for ring: int in range(1, RINGS):
		# Under water nobody can see the far ones, and leaving them out pays for the water.
		_rings[ring].visible = eye.y > surface - UnderWater.CLOSE or HALF * square_size(ring - 1) < UnderWater.FARTHEST


## Lights the water as the sky is now. Connect this to DayNight.
func light(look: DayLook) -> void:
	for each: ShaderMaterial in [material, under_water.material]:
		each.set_shader_parameter(&"to_light", look.to_light())
		each.set_shader_parameter(&"direct_light", look.direct_light())
		each.set_shader_parameter(&"shade_light", look.shade_light())
	under_water.material.set_shader_parameter(&"sun_light", look.sun_light())


## The height that the water is drawn at near the camera: in steps, and the same all over each square meter.
static func drawn_height(at: Vector2, time: float) -> float:
	return snappedf(WaveField.height(at.floor() + Vector2(0.5, 0.5), time), STEP)


func _update_charts(eye: Vector3) -> void:
	prepare(eye)
	var busy: bool = false
	for title: String in charts:
		var chart: SeaChart = charts[title]
		if chart.take():
			for each: ShaderMaterial in [material, under_water.material]:
				each.set_shader_parameter(title + "_colors", chart.texture)
				each.set_shader_parameter(title + "_chart", Vector3(chart.corner.x, chart.corner.y, chart.width()))
		busy = busy or chart.is_busy()
	if busy and not is_in_group(ScreenshotTaker.LOADING_GROUP):
		add_to_group(ScreenshotTaker.LOADING_GROUP)
	elif not busy and is_in_group(ScreenshotTaker.LOADING_GROUP):
		remove_from_group(ScreenshotTaker.LOADING_GROUP)


## Where the middle of a ring sits, as world x and z. It moves two squares at a time,
## so squares never slide along with the camera and the edge always meets the squares of the next ring.
static func ring_place(ring: int, eye: Vector3) -> Vector2:
	var step: float = square_size(ring) * 2.0
	return (Vector2(eye.x, eye.z) / step).floor() * step


## Width in meters of the squares in a ring.
static func square_size(ring: int) -> float:
	return float(1 << ring)


## The mesh whose hole is this many squares off center.
func ring_mesh(hole: Vector2i) -> ArrayMesh:
	return _meshes[hole]


## Builds a ring out of 1 m squares; scaling it gives the others.
## Every point carries the middle of its own square (UV) and of the square it is a wall toward (UV2).
## The shader puts the point at its own square's height, so a wall always spans exactly from one square to the next.
static func _build(hole: Vector2i) -> ArrayMesh:
	var squares: Squares = Squares.new()
	var inner: Rect2i = Rect2i()
	if hole != NO_HOLE:
		inner = Rect2i(hole - Vector2i.ONE * (HALF / 2), Vector2i.ONE * HALF)
	for x: int in range(-HALF, HALF):
		for z: int in range(-HALF, HALF):
			var square: Vector2i = Vector2i(x, z)
			if inner.has_point(square):
				continue
			var middle: Vector2 = Vector2(square) + Vector2(0.5, 0.5)
			for side: Vector2i in SIDES:
				var next: Vector2i = square + side
				if inner.has_point(next):
					continue  # The ring inside builds this wall.
				if maxi(next.x, next.y) >= HALF or mini(next.x, next.y) < -HALF:
					squares.add_wall(middle, side, _middle_of_big_square(next))
				elif side == Vector2i.RIGHT or side == Vector2i.DOWN:
					squares.add_wall(middle, side, Vector2(next) + Vector2(0.5, 0.5))
			squares.add_top(middle)
	return squares.finish()


## The next ring's squares are two of ours wide.
static func _middle_of_big_square(square: Vector2i) -> Vector2:
	return (Vector2(square) / 2.0).floor() * 2.0 + Vector2.ONE


## Collects the points and triangles of one mesh.
class Squares:
	extends RefCounted

	var _points: PackedVector3Array = []
	var _normals: PackedVector3Array = []
	var _own: PackedVector2Array = []
	var _toward: PackedVector2Array = []
	var _indices: PackedInt32Array = []

	func add_top(middle: Vector2) -> void:
		var first: int = _points.size()
		for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
			_add(middle + corner, Vector3.UP, middle, middle)
		_indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])

	func add_wall(middle: Vector2, side: Vector2i, toward: Vector2) -> void:
		var first: int = _points.size()
		var out: Vector2 = Vector2(side)
		var along: Vector2 = Vector2(-out.y, out.x) * 0.5
		var edge: Vector2 = middle + out * 0.5
		var normal: Vector3 = Vector3(out.x, 0.0, out.y)
		_add(edge - along, normal, middle, toward)
		_add(edge + along, normal, middle, toward)
		_add(edge + along, -normal, toward, middle)
		_add(edge - along, -normal, toward, middle)
		_indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])

	func finish() -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points
		arrays[Mesh.ARRAY_NORMAL] = _normals
		arrays[Mesh.ARRAY_TEX_UV] = _own
		arrays[Mesh.ARRAY_TEX_UV2] = _toward
		arrays[Mesh.ARRAY_INDEX] = _indices
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.custom_aabb = AABB(Vector3(-HALF, -WAVE_ROOM, -HALF), Vector3(HALF * 2, WAVE_ROOM * 2.0, HALF * 2))
		return mesh

	func _add(at: Vector2, normal: Vector3, own: Vector2, toward: Vector2) -> void:
		_points.append(Vector3(at.x, 0.0, at.y))
		_normals.append(normal)
		_own.append(own)
		_toward.append(toward)
