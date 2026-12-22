class_name PropKind
extends RefCounted
## What is true of one kind of thing that stands in the world. Described in data/props.json.


## Overlapping less than this is only touching, in meters.
const TOUCH: float = 0.03


## One solid piece of it, in the model's own space.
class Part:
	var shape: Shape3D
	var size: Vector3
	var middle: Vector3


	## Whether someone's feet, in the model's own space, are where they'd be inside it rather than touching it.
	func holds(feet: Vector3) -> bool:
		var from: Vector3 = feet - middle
		if from.y > size.y / 2.0 - TOUCH or from.y + PlayerMotor.HEIGHT < TOUCH - size.y / 2.0:
			return false
		var flat: Vector2 = Vector2(from.x, from.z)
		var away: float = flat.length() - size.x / 2.0
		if shape is BoxShape3D:
			away = (flat.abs() - Vector2(size.x, size.z) / 2.0).max(Vector2.ZERO).length()
		return away < PlayerMotor.RADIUS - TOUCH


## Permanent: saved games refer to it.
var id: StringName
## The model as one mesh, for drawing many at once.
var mesh: Mesh
## Wider than a block, so it stands on the lowest of its own column and the four beside it.
var wide: bool
var solid: Array[Part] = []
