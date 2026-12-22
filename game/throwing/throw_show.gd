class_name ThrowShow
extends Node3D
## Shows and sounds what Throwing reports. It decides nothing.

## Arms, left and right, in radians: 0 hangs down and PI points up.
const TOSS: Vector2 = Vector2(0.4, 2.7)
const REACH: Vector2 = Vector2(1.7, 1.7)

var game: Game
var _effects: GunShow


func _init(owner_game: Game, effects: GunShow) -> void:
	name = "ThrowShow"
	game = owner_game
	_effects = effects
	game.throwing.thrown.connect(func(player: int, item: ThrownItem) -> void:
		_pose(player, TOSS, 0.25)
		_effects._play("throw", item.position))
	game.throwing.reached_out.connect(func(player: int) -> void:
		_pose(player, REACH, Tuning.number("throwing.catch_seconds")))
	game.throwing.caught.connect(func(player: int, at: Vector3) -> void:
		_pose(player, REACH, 0.3)
		_effects._play("catch", at))
	game.throwing.bonked.connect(func(_player: int, at: Vector3) -> void:
		_effects._show(&"stars", _effects, at, Vector3.UP)
		_effects._play("bonk", at))


func _pose(player: int, arms: Vector2, seconds: float) -> void:
	var visual: PirateVisual = game.visual_of(player)
	if visual != null:
		visual.pose_arms(arms, seconds)
