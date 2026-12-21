class_name PropKind
extends RefCounted
## What is true of one kind of thing that stands in the world. Described in data/props.json.


## One solid piece of it, in the model's own space.
class Part:
	var shape: Shape3D
	var middle: Vector3


## Permanent: saved games refer to it.
var id: StringName
## The model as one mesh, for drawing many at once.
var mesh: Mesh
## Wider than a block, so it stands on the lowest of its own column and the four beside it.
var wide: bool
var solid: Array[Part] = []
