class_name Impact
extends RefCounted
## Where something flying met something solid, or the sea.

var position: Vector3
var normal: Vector3
## How fast the thing it met is moving there, such as a ship's deck.
var velocity: Vector3 = Vector3.ZERO


func _init(at: Vector3, facing: Vector3, moving: Vector3 = Vector3.ZERO) -> void:
	position = at
	normal = facing
	velocity = moving
