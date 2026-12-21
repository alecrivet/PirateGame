class_name ShipState
extends RefCounted
## Everything that changes about a ship.

var id: int = 0
## When this was true, in shared game time.
var time: float = 0.0
## World x and z.
var position: Vector2 = Vector2.ZERO
## Radians, clockwise seen from above. 0 points to -Z.
var heading: float = 0.0
var speed: float = 0.0
## Where the rudder is, from -1 (left) to 1 (right). It follows steer.
var rudder: float = 0.0
## 0 is furled, 1 is full sail.
var sail: float = 0.0
var anchored: bool = false
var aground: bool = false
## Player at the wheel, or 0.
var wheel_holder: int = 0

# Only the host uses these.
## What the player at the wheel is asking for, from -1 to 1.
var steer: float = 0.0
var backed: float = 0.0
var pivoted: float = 0.0


func forward() -> Vector2:
	return Vector2(sin(heading), -cos(heading))
