class_name DigEffects
extends Node3D
## What everyone sees and hears when land is dug: the block hops out to whoever dug it, or drops into
## place, with dust in its own colors.

## Just outside the real block, so the two don't flicker.
const LOOSE: float = 1.02
const SMALLEST: float = 0.25
const CHEST: float = 1.1
## A new block stays this much longer after it lands, until the real one is drawn.
const STAYS: float = 0.1


class HoppingBlock:
	extends MeshInstance3D
	var from: Vector3
	var to: Vector3
	var from_size: float
	var to_size: float
	var height: float = 0.0
	var turns: float = 0.0
	var seconds: float
	var stays: float = 0.0
	var _age: float = 0.0

	func _ready() -> void:
		_process(0.0)

	func _process(delta: float) -> void:
		_age += delta
		var share: float = clampf(_age / seconds, 0.0, 1.0)
		position = from.lerp(to, share) + Vector3.UP * height * 4.0 * share * (1.0 - share)
		rotation = Vector3(turns, turns * 0.7, 0.0) * TAU * share
		scale = Vector3.ONE * lerpf(from_size, to_size, share)
		if _age >= seconds + stays:
			queue_free()


var _game: Game
var _land: TerrainData


func _init(digging: DigWorld) -> void:
	name = "Effects"
	_game = digging.game
	_land = digging.terrain
	digging.changed.connect(_on_changed)


func _on_changed(plan: DigRules.Plan, player_id: int) -> void:
	var ground: ItemKind = ItemCatalog.kind(plan.item)
	var middle: Vector3 = Vector3(plan.block()) + Vector3.ONE * 0.5
	var block: HoppingBlock = HoppingBlock.new()
	block.mesh = _cube(_land.generator.colors(plan.column.x, plan.column.y, plan.material)[1])
	block.from = middle
	block.to = middle
	if plan.adds():
		block.from += Vector3.UP
		block.from_size = 0.6
		block.to_size = LOOSE
		block.seconds = Tuning.number("dig.land_seconds")
		block.stays = STAYS
	else:
		var digger: PlayerState = _game.state_of(player_id)
		if digger != null:
			block.to = _game.world_place(digger) + Vector3.UP * CHEST
		block.from_size = LOOSE
		block.to_size = SMALLEST
		block.height = Tuning.number("dig.hop_height")
		block.turns = 1.0
		block.seconds = Tuning.number("dig.hop_seconds")
	add_child(block)
	var top: Vector3 = Vector3(middle.x, plan.after, middle.z)
	var dust: CPUParticles3D = EffectCatalog.create(ground.ground_look)
	dust.position += top
	add_child(dust)
	dust.emitting = true
	_play(ground.ground_sound, top, plan)


func _play(sound: StringName, at: Vector3, plan: DigRules.Plan) -> void:
	var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	player.stream = load("res://assets/sounds/%s.wav" % sound)
	player.volume_linear = Tuning.number("dig.loudness")
	player.unit_size = Tuning.number("dig.full_loudness_within")
	player.max_distance = Tuning.number("dig.heard_within")
	# No two blocks sound quite the same, and piling up sounds lower than digging.
	player.pitch_scale = (0.8 if plan.adds() else 1.0) + (hash(plan.block()) & 0xff) / 255.0 * 0.2
	player.position = at
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()


func _cube(color: Color) -> BoxMesh:
	var cube: BoxMesh = BoxMesh.new()
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 1.0
	cube.material = paint
	return cube
