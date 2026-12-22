class_name Sight
extends RefCounted
## Something that can be seen and pointed at. Whoever keeps the thing makes this, so its name is always its own.

var title: String
## Its middle, in the world.
var place: Vector3
## About how far it reaches from there, in meters.
var radius: float
## What it's on, or is, and moves along with. Null for things on land and in the sea.
var ship: Ship


func _init(words: String, at: Vector3, size: float = 0.0, on: Ship = null) -> void:
	title = words
	place = at
	radius = size
	ship = on


## The one that a look along this line means, or null. Things far away look small, so a near miss
## counts, by this many radians. Of several, it's the one that is wholly in front: rum, not the ship it's on.
static func choose(sights: Array[Sight], from: Vector3, way: Vector3, slack: float, farthest: float) -> Sight:
	var best: Sight = null
	var closest: float = INF
	for sight: Sight in sights:
		var along: float = (sight.place - from).dot(way)
		if along <= 0.0 or along - sight.radius > farthest:
			continue
		var miss: float = (from + way * along).distance_to(sight.place) - sight.radius
		if miss <= along * slack and along + sight.radius < closest:
			closest = along + sight.radius
			best = sight
	return best
