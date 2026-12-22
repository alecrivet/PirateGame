class_name Pointing
extends Node
## "Look over there!" Whoever points decides what they saw, as only they know what was on their screen.
## The host passes it on, and everyone nearby gets a marker there for a few seconds.
## It knows no names: each source is asked what it has, and those things say what they're called.

const SHOUT: String = "shout"
const SHOULDER: Vector3 = Vector3(0.25, 1.12, 0.0)
## An arm doesn't bend further around than this, in degrees.
const WIDEST: float = 100.0
const LONGEST_TITLE: int = 48
const NOTHING_THERE: String = "Over there"
## Pointing at the sky marks a spot this far away.
const SKY: float = 500.0

var game: Game
## Each is a func(from: Vector3, way: Vector3) -> Array[Sight] with whatever could be along that line.
## Add yours here, and people can point at it.
var sources: Array[Callable] = []
## This player is looking for something to point at.
var looking: bool = false

var _arms: Dictionary[int, Marker] = {}
## Host only: when each player last pointed.
var _last: Dictionary[int, float] = {}
var _time: float = 0.0


func _init(owner_game: Game) -> void:
	name = "Pointing"
	game = owner_game
	sources = [game.sights, game.items.sights, game.ground.sights]
	game.net.player_removed.connect(func(id: int) -> void:
		_arms.erase(id)
		_last.erase(id))
	game.net.left.connect(func(_reason: String) -> void:
		looking = false
		_arms.clear()
		_last.clear())


# --- This player ---

## What is in the middle of the screen. Null only when there is no game.
func seen() -> Sight:
	if game.player == null:
		return null
	var camera: CameraRig = game.player.camera
	var way: Vector3 = -camera.basis.z
	# Nothing between the camera and the player counts.
	return look(camera.position + way * camera.distance, way)


func look(from: Vector3, way: Vector3) -> Sight:
	var hit: Impact = game.guns.trace(from, from + way * Gunnery.FARTHEST_AIM)
	var sea: bool = hit != null and hit.position.y <= WaveField.height(Vector2(hit.position.x, hit.position.z), game.clock.render_time()) + 0.1
	# The sea hides nothing: whatever stands behind that bit of water is what they mean.
	var farthest: float = from.distance_to(hit.position) + 1.0 if hit != null and not sea else INF
	var sights: Array[Sight] = []
	for source: Callable in sources:
		sights.append_array(source.call(from, way))
	var best: Sight = Sight.choose(sights, from, way, deg_to_rad(Tuning.number("pointing.slack_degrees")), farthest)
	if best != null:
		return best
	var place: Vector3 = from + way * SKY
	if hit != null:
		place = hit.position
	elif way.y < 0.0 and -from.y / way.y < Tuning.number("pointing.reach"):
		place = from + way * (-from.y / way.y)
	else:
		return Sight.new(NOTHING_THERE, place)
	var ship: Ship = game.ship_at(place)
	var title: String = ship.layout.title if ship != null else game.ground.name_at(place)
	return Sight.new(title if title != "" else NOTHING_THERE, place, 0.0, ship)


func point() -> void:
	var sight: Sight = seen()
	if sight == null or not _may(game.player.current_state(0.0)):
		return
	# Above it, where it doesn't hide the thing.
	var place: Vector3 = sight.place + Vector3.UP * sight.radius
	if sight.ship != null:
		_ask.rpc_id(1, sight.title, sight.ship.pose().affine_inverse() * place, sight.ship.state.id)
	else:
		_ask.rpc_id(1, sight.title, place, -1)


# --- Deciding, on the host ---

func _may(state: PlayerState) -> bool:
	return state != null and game.net.features.on(&"pointing") and state.mode != PlayerMotor.Mode.LADDER


@rpc("any_peer", "call_local", "reliable")
func _ask(title: String, place: Vector3, ship_id: int) -> void:
	var asker: int = multiplayer.get_remote_sender_id()
	if not game.net.is_host() or not _may(game.state_of(asker)):
		return
	if not place.is_finite() or title.length() > LONGEST_TITLE or (ship_id >= 0 and not game.ships.has(ship_id)):
		return
	if _time - _last.get(asker, -INF) < Tuning.number("pointing.rest_seconds"):
		return
	_last[asker] = _time
	_show.rpc(asker, title, place, ship_id)


# --- On every PC ---

@rpc("authority", "call_local", "reliable")
func _show(player: int, title: String, place: Vector3, ship_id: int) -> void:
	# Someone still arriving knows neither the player nor the ship yet, and it's over in a moment.
	if game.player == null or game.state_of(player) == null or (ship_id >= 0 and not game.ships.has(ship_id)):
		return
	if game.player.motor.world_position().distance_to(game.world_place(game.state_of(player))) > Tuning.number("pointing.seen_within"):
		return
	var info: PlayerInfo = game.net.players[player]
	var marker: Marker = Marker.new(title + "!", place, game.ships.get(ship_id))
	marker.by = info.name
	marker.color = PirateVisual.coat(info.color_index)
	marker.left = Tuning.number("pointing.marker_seconds")
	game.markers.put(StringName("point/%d" % player), marker)
	_arms[player] = marker
	Voice.say(game.visual_of(player), SHOUT)
	if player == game.net.my_id():
		game.player.face(marker.world() - game.player.motor.world_position())


func _physics_process(delta: float) -> void:
	_time += delta


## The arm follows the spot while they move or turn.
func pose_of(player: int, visual: PirateVisual) -> Dictionary[StringName, Vector3]:
	var pose: Dictionary[StringName, Vector3] = {}
	var marker: Marker = _arms.get(player)
	if marker == null:
		return pose
	if marker.age > Tuning.number("pointing.arm_seconds") or not game.net.features.on(&"pointing"):
		_arms.erase(player)
		return pose
	var way: Vector3 = (visual.global_transform.affine_inverse() * marker.world() - SHOULDER).normalized()
	var turn: float = clampf(rad_to_deg(atan2(-way.x, -way.z)), -WIDEST, WIDEST)
	pose[&"arm_right"] = Vector3(90.0 + rad_to_deg(asin(way.y)), turn, 0.0)
	return pose
