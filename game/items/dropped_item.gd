class_name DroppedItem
extends Node3D
## A stack lying around: on the ground, on a deck, or floating.

var id: int
var stack: ItemStack
## What it lies on, or null.
var ship: Ship = null
## Relative to the ship if there is one.
var spot: Vector3
var afloat: bool = false


func _init(number: int, what: ItemStack, where: Vector3, on: Ship, floats: bool) -> void:
	id = number
	stack = what
	spot = where
	ship = on
	afloat = floats
	var model: Node3D = VoxelModels.create(ItemCatalog.kind(stack.kind).model)
	# Turned differently from its neighbors, but the same on every screen.
	model.rotation.y = id * 2.4
	add_child(model)


func draw(time: float) -> void:
	if ship != null:
		transform = ship.pose() * Transform3D(Basis.IDENTITY, spot)
	else:
		position = spot
		if afloat:
			position.y = WaveField.height(Vector2(spot.x, spot.z), time) - 0.05
