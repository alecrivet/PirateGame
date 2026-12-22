class_name Marker
extends RefCounted
## Shows everyone on this PC where something is. Pointing uses it, and so can a party or a map.

var title: String
## Who it's from, or "".
var by: String = ""
var color: Color = Color.WHITE
## Relative to the ship if there is one, so it moves along.
var place: Vector3
var ship: Ship
## Seconds until it goes. INF stays until it's removed.
var left: float = INF
var age: float = 0.0


func _init(words: String, at: Vector3, on: Ship = null) -> void:
	title = words
	place = at
	ship = on


func world() -> Vector3:
	return ship.pose() * place if ship != null else place
