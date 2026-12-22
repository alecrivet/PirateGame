class_name Creature
extends RefCounted
## One creature: where the seed put it, and its latest leap.
## Where it is at any moment follows from those and the shared time, so every PC sees it in the same place.

var spot: SeaSpot
var kind: CreatureKind
## The latest leap, as world x and z. Until the first one, it has always been at its spot.
var from: Vector2
var to: Vector2
## When it leaves the water, in shared game time. It winds up before this.
var start: float = -INF


func _init(home: SeaSpot, what: CreatureKind) -> void:
	spot = home
	kind = what
	from = home.position
	to = home.position


func leap(leap_from: Vector2, leap_to: Vector2, when: float) -> void:
	from = leap_from
	to = leap_to
	start = when


## How much of its latest leap it has done, from 0 to 1.
func flown(time: float) -> float:
	return clampf((time - start) / kind.leap_time, 0.0, 1.0)


## Its middle: on the waves when it rests, above them when it leaps.
func place(time: float) -> Vector3:
	var share: float = flown(time)
	var at: Vector2 = from.lerp(to, share)
	var water: float = lerpf(WaveField.height(from, time), WaveField.height(to, time), share)
	return Vector3(at.x, water + 4.0 * kind.leap_height * share * (1.0 - share), at.y)
