class_name FlatGround
extends Ground
## Two plain square islands 400 m apart, for building and testing everything else.

const SIZE: float = 80.0
const TOP: float = 2.0
const SECOND: Vector2 = Vector2(0.0, -400.0)


func _ready() -> void:
	_add_island(Vector2.ZERO)
	_add_island(SECOND)
	add_dock()


func dock_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, TOP, -SIZE / 2.0))


func is_land(point: Vector2, _draft: float) -> bool:
	for center: Vector2 in [Vector2.ZERO, SECOND]:
		var away: Vector2 = (point - center).abs()
		if away.x <= SIZE / 2.0 and away.y <= SIZE / 2.0:
			return true
	return false


func _add_island(center: Vector2) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	_add_box(body, Vector3(SIZE, 20.0, SIZE), Vector3.ZERO)
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(SIZE, 20.0, SIZE)
	var grass: StandardMaterial3D = StandardMaterial3D.new()
	grass.albedo_color = Color(0.36, 0.55, 0.25)
	mesh.material = grass
	var shown: MeshInstance3D = MeshInstance3D.new()
	shown.mesh = mesh
	body.add_child(shown)
	body.position = Vector3(center.x, TOP - 10.0, center.y)
	add_child(body)
