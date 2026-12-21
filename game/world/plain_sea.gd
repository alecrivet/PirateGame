class_name PlainSea
extends MeshInstance3D
## A flat blue sheet standing in for the ocean until issue 3 is merged.


func _ready() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(4000, 4000)
	var water: StandardMaterial3D = StandardMaterial3D.new()
	water.albedo_color = Color(0.1, 0.38, 0.55)
	water.roughness = 0.4
	plane.material = water
	mesh = plane
