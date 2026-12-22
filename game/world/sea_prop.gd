class_name SeaProp
extends RefCounted
## One thing standing in the sea. It never moves.

var kind: StringName
var title: String
## World x and z.
var position: Vector2
## Radians.
var turn: float
var shape: SolidShape


func _init(spot: SeaSpot, solid: SolidShape) -> void:
	kind = spot.rule.kind
	title = spot.rule.title
	position = spot.position
	turn = spot.turn
	shape = solid


## Its model and solid shape both have their origin at sea level.
func transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(position.x, 0.0, position.y))


## Height of the highest solid thing at a place in the world, or -INF.
func top_at(point: Vector2) -> float:
	return shape.top_at((point - position).rotated(turn))
