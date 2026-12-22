class_name CreatureRules
extends RefCounted
## When a creature leaps, where it comes down and whom it hits. Only the host decides these.

## How many meters past someone on a ship it tries to come down, best first.
## Close by is best, because it then crosses the deck near the top of its leap, clear of the rails.
const PAST: Array[float] = [6.0, 8.0, 4.0, 10.0, 12.0, 14.0, 16.0, 18.0]
## Where they'll be depends on when it gets there, and the other way around. This many guesses settle it.
const GUESSES: int = 4


## Where it lands if it starts winding up now, or Vector2.INF if it stays where it is.
## can_land is func(point: Vector2) -> bool.
static func landing(creature: Creature, people: Array[Prey], ships: Array[Course], time: float, can_land: Callable) -> Vector2:
	var kind: CreatureKind = creature.kind
	if time < creature.start + kind.leap_time + kind.rest:
		return Vector2.INF
	var from: Vector2 = creature.to
	var near: Array[Prey] = people.filter(func(prey: Prey) -> bool:
		return prey.mode != PlayerMotor.Mode.LAND and prey.place_in(0.0).distance_to(from) <= kind.notice)
	if near.is_empty() or _is_under_a_ship(ships, from, kind.wind_up, 0.0):
		return Vector2.INF
	near.sort_custom(func(a: Prey, b: Prey) -> bool:
		return a.place_in(0.0).distance_to(from) < b.place_in(0.0).distance_to(from))
	for prey: Prey in near:
		# It comes down right on top of a swimmer.
		for past: float in PAST if prey.course.layout != null else [0.0] as Array[float]:
			var to: Vector2 = _beyond(prey, from, past, kind)
			if from.distance_to(to) <= kind.leap_length and can_land.call(to) \
					and not _is_under_a_ship(ships, to, kind.wind_up + kind.leap_time, kind.size / 2.0):
				return to
	return Vector2.INF


## Whether it touches someone between two moments. Feet is where they stand in the world.
static func touches(creature: Creature, before: float, now: float, feet: Vector3) -> bool:
	if now < creature.start or before > creature.start + creature.kind.leap_time:
		return false
	var nearest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
			creature.place(before), creature.place(now),
			feet + Vector3.UP * PlayerMotor.RADIUS, feet + Vector3.UP * (PlayerMotor.HEIGHT - PlayerMotor.RADIUS))
	return nearest[0].distance_to(nearest[1]) <= creature.kind.size / 2.0 + PlayerMotor.RADIUS


## How whoever it hits is thrown: the way it was going, and as much upward.
static func push(creature: Creature) -> Vector3:
	var along: Vector2 = (creature.to - creature.from).normalized()
	return Vector3(along.x, 1.0, along.y).normalized() * creature.kind.shove


## The place this far past someone, in line with where they'll be when it gets to them.
static func _beyond(prey: Prey, from: Vector2, past: float, kind: CreatureKind) -> Vector2:
	var share: float = 1.0
	var meet: Vector2 = Vector2.ZERO
	for i: int in GUESSES:
		meet = prey.place_in(kind.wind_up + kind.leap_time * share)
		var away: float = from.distance_to(meet)
		share = away / (away + past) if past > 0.0 else 1.0
	return meet + from.direction_to(meet) * past


static func _is_under_a_ship(ships: Array[Course], place: Vector2, seconds: float, room: float) -> bool:
	return ships.any(func(ship: Course) -> bool: return ship.covers(place, seconds, room))
