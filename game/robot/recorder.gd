class_name Recorder
extends Node
## Measures how smooth a game looks on this PC: frame times, and how others move on deck.

## Shorter moments than this (s) say nothing reliable about speed.
const SHORTEST: float = 0.001

var game: Game
## Ignore the first moments, while people are still arriving.
var warm_up: float = 6.0

var _time: float = 0.0
var _frames: PackedFloat32Array = []
var _first: Dictionary[int, Vector3] = {}
var _last: Dictionary[int, Vector3] = {}
var _last_time: Dictionary[int, float] = {}
var _drift: Dictionary[int, float] = {}
## Fastest movement seen between two frames, in m/s of game time. Frame lengths would mislead, because
## a frame can be drawn late and Godot reports long ones as shorter.
var _fastest: Dictionary[int, float] = {}
var _seen: Dictionary[int, int] = {}
var _speed_total: float = 0.0


func _ready() -> void:
	game.drawn.connect(_on_drawn)



func _on_drawn() -> void:
	var delta: float = get_process_delta_time()
	_time += delta
	if _time < warm_up or not game.ships.has(Game.SLOOP):
		return
	_frames.append(delta)
	var ship: Ship = game.ships[Game.SLOOP]
	_speed_total += ship.state.speed
	var to_deck: Transform3D = ship.pose().affine_inverse()
	for id: int in game.remotes:
		var remote: RemotePlayer = game.remotes[id]
		if not remote.visible or remote.latest == null or remote.latest.ship_id != Game.SLOOP:
			_last.erase(id)
			continue
		var at: Vector3 = to_deck * remote.position
		_first.get_or_add(id, at)
		_drift[id] = maxf(_drift.get(id, 0.0), at.distance_to(_first[id]))
		_seen[id] = _seen.get(id, 0) + 1
		if _last.has(id):
			var passed: float = remote.drawn_time - _last_time[id]
			if passed < SHORTEST:
				continue
			var moved: Vector3 = at - _last[id]
			_fastest[id] = maxf(_fastest.get(id, 0.0), Vector2(moved.x, moved.z).length() / passed)
		_last[id] = at
		_last_time[id] = remote.drawn_time


func report() -> Dictionary:
	var sorted: PackedFloat32Array = _frames.duplicate()
	sorted.sort()
	var others: Dictionary = {}
	for id: int in _seen:
		var title: String = game.net.players[id].name if game.net.players.has(id) else str(id)
		others[title] = {"drift": _drift.get(id, 0.0), "fastest": _fastest.get(id, 0.0), "frames": _seen[id]}
	var total: float = 0.0
	for frame: float in _frames:
		total += frame
	return {
		"players": game.net.players.size(),
		"mode": game.player.motor.mode if game.player != null else -1,
		"own_position": str(game.player.motor.world_position()) if game.player != null else "",
		"frames": _frames.size(),
		"fps": _frames.size() / total if total > 0.0 else 0.0,
		"frame_ms_99": sorted[int(sorted.size() * 0.99)] * 1000.0 if sorted.size() > 0 else 0.0,
		"round_trip_ms": game.clock.round_trip() * 1000.0,
		"ship_speed": _speed_total / maxi(_frames.size(), 1),
		"on_deck": others,
	}
