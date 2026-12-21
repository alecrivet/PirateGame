class_name PlayerEffects
extends Node
## Shows what is happening to every player. It works everything out from what this PC already knows,
## so nothing is sent, and whoever joins late sees the same.

const SPLASH: StringName = &"splash"

var game: Game

## For each player, the effects on them now, by condition.
var _shown: Dictionary[int, Dictionary] = {}
var _swimming: Dictionary[int, bool] = {}


func _init(owner_game: Game) -> void:
	name = "PlayerEffects"
	game = owner_game
	game.drawn.connect(_update)
	game.net.player_removed.connect(_forget)
	game.net.left.connect(func(_reason: String) -> void:
		_shown.clear()
		_swimming.clear())


func _update() -> void:
	if game.player != null:
		_show(game.player.id, game.player.visual, game.player.motor.mode)
	for id: int in game.remotes:
		var remote: RemotePlayer = game.remotes[id]
		if remote.latest != null:
			_show(id, remote.visual, remote.latest.mode)


func _show(id: int, on: PirateVisual, mode: PlayerMotor.Mode) -> void:
	var effects: Dictionary = _shown.get_or_add(id, {})
	var current: Array[StringName] = game.conditions.of(id).current(game.conditions.now())
	for condition: StringName in effects.keys():
		if not condition in current:
			(effects[condition] as Node).queue_free()
			effects.erase(condition)
	for condition: StringName in current:
		if not effects.has(condition):
			effects[condition] = EffectCatalog.create(ConditionCatalog.kind(condition).look)
			on.add_child(effects[condition])
	var swims: bool = mode == PlayerMotor.Mode.SWIM
	if swims and not _swimming.get(id, true):
		var splash: CPUParticles3D = EffectCatalog.create(SPLASH)
		# On the surface, not on the diver, or it would sink along with them.
		var at: Vector3 = on.global_position
		splash.position += Vector3(at.x, WaveField.height(Vector2(at.x, at.z), game.clock.render_time()), at.z)
		add_child(splash)
		splash.emitting = true
	_swimming[id] = swims


func _forget(id: int) -> void:
	_shown.erase(id)
	_swimming.erase(id)
