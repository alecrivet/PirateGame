class_name MoveInput
extends RefCounted
## What a player is asking for this moment, whether a person, a robot or a test is in control.

## x is right, y is back, as seen from the way the player looks.
var direction: Vector2 = Vector2.ZERO
var run: bool = false
var jump: bool = false
