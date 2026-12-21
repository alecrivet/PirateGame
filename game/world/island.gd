class_name Island
extends RefCounted
## One island: which, where, how big. IslandMap makes them, and nothing changes afterward.

## Permanent for a seed and IslandGenerator.VERSION, so it can be saved and sent. It is the island's square of the map.
var id: Vector2i
var title: String = ""
var kind: IslandKind
## In world x and z.
var center: Vector2
## No land is further out than this.
var radius: float
## About how tall it is, in meters.
var peak: float
## Points where its gentle side or its gate is.
var facing: Vector2
## Beyond this it doesn't shape the seabed.
var reach: float


## Meters from its shoreline circle; below zero is inside.
func away(point: Vector2) -> float:
	return center.distance_to(point) - radius
