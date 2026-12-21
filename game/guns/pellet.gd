class_name Pellet
extends RefCounted
## One flying thing: a lead ball or a grenade. Every PC flies its own copy, to draw it; only the
## host's copy counts.

enum End {FLYING, STOPPED, BURST}

## Kept this far off what it bounced on, so the next step starts outside it.
const SKIN: float = 0.05
const STEP: float = 1.0 / 60.0

var kind: GunKind
var position: Vector3
var velocity: Vector3
var age: float = 0.0
var flown: float = 0.0
var end: End = End.FLYING


func _init(gun: GunKind, from: Vector3, speed: Vector3) -> void:
	kind = gun
	position = from
	velocity = speed


## Moves on. Trace is func(from: Vector3, to: Vector3) -> Impact, or null if nothing is in the way.
func step(delta: float, trace: Callable) -> void:
	if end != End.FLYING:
		return
	velocity.y -= kind.drop * delta
	var to: Vector3 = position + velocity * delta
	var hit: Impact = trace.call(position, to)
	flown += position.distance_to(to if hit == null else hit.position)
	age += delta
	if hit == null:
		position = to
	elif kind.bounce > 0.0:
		position = hit.position + hit.normal * SKIN
		velocity = hit.velocity + (velocity - hit.velocity).bounce(hit.normal) * kind.bounce
	else:
		position = hit.position
		stop()
	if end == End.FLYING and (flown >= kind.range or (kind.fuse > 0.0 and age >= kind.fuse)):
		stop()


func stop() -> void:
	end = End.BURST if kind.blast > 0.0 else End.STOPPED


## Which way each pellet of a shot goes. The same seed gives the same shot on every PC.
static func scatter(kind: GunKind, aim: Vector3, seeded: int) -> Array[Vector3]:
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = seeded
	var side: Vector3 = aim.cross(Vector3.UP if absf(aim.y) < 0.99 else Vector3.RIGHT).normalized()
	var found: Array[Vector3] = []
	for i: int in kind.pellets:
		# The root spreads them evenly over the circle instead of crowding the middle.
		var stray: float = deg_to_rad(kind.spread) * sqrt(chance.randf())
		found.append(aim.rotated(side, stray).rotated(aim, chance.randf() * TAU))
	return found
