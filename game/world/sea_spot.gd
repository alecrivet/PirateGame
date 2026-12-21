class_name SeaSpot
extends RefCounted
## Where the seed puts one thing in the sea.

var rule: SeaRule
## With the rule, this is what makes it the same one on every PC.
var square: Vector2i
## World x and z.
var position: Vector2
## Radians.
var turn: float


## Permanent name, the same on every PC.
func key() -> StringName:
	return StringName("%s/%s/%d,%d" % [rule.biome, rule.kind, square.x, square.y])
