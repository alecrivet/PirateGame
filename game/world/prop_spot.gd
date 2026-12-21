class_name PropSpot
extends RefCounted
## Where one decoration stands.

## Name of its model: assets/models/<kind>.glb
var kind: StringName = &""
## In the world, on top of the ground. Never scaled, so collision shapes can use it as it is.
var transform: Transform3D = Transform3D.IDENTITY


func _init(spot_kind: StringName, spot_transform: Transform3D) -> void:
	kind = spot_kind
	transform = spot_transform
