class_name MenuView
extends Node3D
## What's behind the main menu: the real dock of this world, with a sloop waiting at it, seen from the water.

## From the shore end of the dock, with -Z pointing out to sea.
const EYE: Vector3 = Vector3(9.0, 5.0, -33.0)
const TARGET: Vector3 = Vector3(1.5, 4.0, -8.0)
## The view swings this far to each side, in radians, and back once in this many seconds.
const SWING: float = 0.22
const SWING_SECONDS: float = 80.0

var game: Game

var _camera: Camera3D = Camera3D.new()
var _ship: Ship = null
var _passed: float = 0.0


## Where the camera is, from -1 at one end of its swing to 1 at the other, relative to the dock.
static func eye(swing: float) -> Vector3:
	return TARGET + Basis(Vector3.UP, SWING * swing) * (EYE - TARGET)


func _ready() -> void:
	_camera.far = 3000.0
	add_child(_camera)
	game.started.connect(_close)
	_close()


func open() -> void:
	# After a game, the land that's loaded is wherever the player was.
	game.ground.set_anchors([game.ground.dock_spawn().origin])
	if _ship == null:
		_ship = Ship.new()
		_ship.setup(0, ShipLayout.load_file("res://ships/sloop_layout.json"))
		_ship.state.position = game.ground.berth_position(5.0)
		_ship.state.heading = game.ground.berth_heading()
		_ship.state.anchored = true
		add_child(_ship)
	_camera.make_current()
	show()
	set_process(true)


func _close() -> void:
	hide()
	set_process(false)
	if _ship != null:
		_ship.queue_free()
		_ship = null


func _process(delta: float) -> void:
	_passed += delta
	_ship.update_pose(game.clock.render_time())
	var dock: Transform3D = game.ground.dock_transform()
	_camera.look_at_from_position(dock * eye(sin(_passed * TAU / SWING_SECONDS)), dock * TARGET)
