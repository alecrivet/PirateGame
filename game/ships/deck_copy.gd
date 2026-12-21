class_name DeckCopy
extends StaticBody3D
## An unseen, unmoving copy of a ship's solid parts, parked far below the world.
## Players aboard collide with this instead of the real, rocking ship, so the deck never moves under them.

const DEPTH: float = -2000.0
const SPACING: float = 200.0


func _init(layout: ShipLayout, ship_id: int) -> void:
	position = Vector3(ship_id * SPACING, DEPTH, 0.0)
	for box: AABB in layout.boxes:
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = box.size
		var part: CollisionShape3D = CollisionShape3D.new()
		part.shape = shape
		part.position = box.get_center()
		add_child(part)


func to_copy(local: Vector3) -> Vector3:
	return position + local


func to_local_position(copy_position: Vector3) -> Vector3:
	return copy_position - position
