extends Scenario
## Two crew members sail the sloop from the dock to the first island it faces, using the game's own rules.

const PILOT: int = 1
const HAND: int = 2
const FULL_SAIL: int = 2
## The crew looks around this often, in seconds.
const LOOK_SECONDS: float = 0.1
## Clear water to have on every side of the place to anchor, in meters.
const ROOM: int = 15
## Drops anchor within this distance of that place.
const CLOSE: float = 15.0


var ship: ShipState = ShipState.new()

var _layout: ShipLayout
## Only asked where the land is. It never joins the scene, so nothing is loaded or drawn.
var _world: World
var _is_blocked: Callable
var _model: SailModel
var _control: ShipControl
var _aboard: Dictionary[int, Vector3] = {}
var _goal: Vector2 = Vector2.ZERO
var _sail: int = 0
var _until_look: float = 0.0
var _is_there: bool = false
var _was_aground: bool = false
var _groundings: int = 0


func limits() -> Dictionary[String, Vector2]:
	return {"arrived.mean": Vector2(0.99, 1.0), "stuck.mean": Vector2(0.0, 0.0)}


func begin(run_seed: int, _options: Dictionary) -> void:
	_layout = ShipLayout.load_file("res://ships/sloop_layout.json")
	_world = World.new(run_seed)
	_is_blocked = _world.is_blocked.bind(_layout.draft)
	_model = SailModel.new(_layout)
	_control = ShipControl.new(ship, _layout)
	_aboard = {PILOT: _layout.points[&"wheel"], HAND: _layout.points[&"anchor"]}
	ship.position = _world.berth_position(5.0)
	ship.heading = _world.berth_heading()
	ship.anchored = true
	_goal = _place_to_anchor()
	_control.tick(0.0, _aboard)
	_control.use(PILOT, &"wheel")


func step(delta: float) -> bool:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = LOOK_SECONDS
		_work()
	_control.tick(delta, _aboard)
	_model.step(ship, delta, _is_blocked)
	if ship.aground and not _was_aground:
		_groundings += 1
	_was_aground = ship.aground
	return not _is_moored()


func report() -> Dictionary:
	return {"arrived": _is_moored(), "stuck": ship.aground, "groundings": _groundings}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _world != null:
		_world.free()


func _is_moored() -> bool:
	return _is_there and ship.anchored and ship.sail == 0.0 and ship.speed < 0.1


## What the crew does after a look around.
func _work() -> void:
	_is_there = _is_there or ship.position.distance_to(_goal) < CLOSE
	if _is_there:
		_set_anchor(true)
		_set_sail(0)
	elif ship.aground:
		# With the sail furled and the anchor up, the ship works itself free.
		_set_anchor(false)
		_set_sail(0)
	else:
		_set_anchor(false)
		_set_sail(FULL_SAIL)
	_control.steer(PILOT, Helmsman.steer(ship, _goal, _is_blocked))


func _set_anchor(down: bool) -> void:
	if ship.anchored != down:
		_go_and_use(&"anchor")


## Each use moves the sail one setting on.
func _set_sail(setting: int) -> void:
	while _sail != setting:
		_go_and_use(&"sail")
		_sail = (_sail + 1) % ShipControl.SAIL_SETTINGS.size()


## Walking there takes no time, which is close enough for timing a voyage.
func _go_and_use(point: StringName) -> void:
	_aboard[HAND] = _layout.points[point]
	_control.tick(0.0, _aboard)
	_control.use(HAND, point)


## As close to that island as clear water goes, on the side facing the dock.
func _place_to_anchor() -> Vector2:
	var stop: Island = _world.terrain.generator.first_stop
	var out: Vector2 = stop.center.direction_to(ship.position)
	var away: float = stop.radius + 40.0
	# There may be ice off the beach.
	while not _has_room(stop.center + out * away):
		away += 2.0
	while _has_room(stop.center + out * (away - 2.0)):
		away -= 2.0
	return stop.center + out * away


func _has_room(place: Vector2) -> bool:
	for x: int in range(-ROOM, ROOM + 1):
		for z: int in range(-ROOM, ROOM + 1):
			if x * x + z * z <= ROOM * ROOM and _is_blocked.call(place + Vector2(x, z)):
				return false
	return true
