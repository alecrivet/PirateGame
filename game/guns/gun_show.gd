class_name GunShow
extends Node3D
## Draws and sounds everything that Gunnery reports. It decides nothing.

const MUZZLE: float = 1.0
const IRON: Color = Color("3a3b42")
const LIT: Color = Color("ff9a2e")
## A grenade about to burst glows this long before, so people can run.
const WARNING: float = 0.6
const MOST: int = 256

var game: Game

var _pellets: MultiMesh = MultiMesh.new()


func _init(owner_game: Game) -> void:
	name = "GunShow"
	game = owner_game
	game.guns.fired.connect(_on_fired)
	game.guns.burst.connect(_on_burst)
	game.drawn.connect(_draw_pellets)
	var cube: BoxMesh = BoxMesh.new()
	cube.size = Vector3.ONE
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cube.material = paint
	_pellets.transform_format = MultiMesh.TRANSFORM_3D
	_pellets.use_colors = true
	_pellets.mesh = cube
	_pellets.instance_count = MOST
	_pellets.visible_instance_count = 0
	var shown: MultiMeshInstance3D = MultiMeshInstance3D.new()
	shown.multimesh = _pellets
	# They fly anywhere, so there is no box to cull them by.
	shown.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	add_child(shown)


func _on_fired(shooter: int, kind: GunKind, from: Vector3, aim: Vector3) -> void:
	var muzzle: Vector3 = from + aim * MUZZLE
	var state: PlayerState = game.state_of(shooter)
	# Smoke from a ship stays with the ship.
	var on: Node3D = game.ships.get(state.ship_id) if state != null and state.ship_id >= 0 else null
	for effect: StringName in [&"muzzle_flash", &"gun_smoke"]:
		_show(effect, on if on != null else self, muzzle, aim)
	_play(kind.sound, muzzle)
	var visual: PirateVisual = game.visual_of(shooter)
	if visual != null:
		visual.recoil()


func _on_burst(_kind: GunKind, at: Vector3) -> void:
	for effect: StringName in [&"blast_flash", &"blast_debris", &"blast_smoke"]:
		_show(effect, self, at, Vector3.UP)
	_play("burst", at)


func _show(effect: StringName, on: Node3D, at: Vector3, toward: Vector3) -> void:
	var made: CPUParticles3D = EffectCatalog.create(effect)
	on.add_child(made)
	# Cubes fly up from the effect, so its up is turned toward where they should go.
	made.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, toward)), at) if toward.y > -0.999 else Transform3D(Basis(Vector3.RIGHT, PI), at)
	made.emitting = true


func _play(title: String, at: Vector3) -> void:
	var sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	sound.stream = load("res://assets/sounds/%s.wav" % title)
	sound.volume_linear = Tuning.number("sound.gun_loudness")
	sound.unit_size = Tuning.number("sound.gun_full_distance")
	sound.max_distance = Tuning.number("sound.gun_heard_within")
	sound.finished.connect(sound.queue_free)
	add_child(sound)
	sound.global_position = at
	sound.play()


func _draw_pellets() -> void:
	var flying: Array[Pellet] = game.guns.flying()
	_pellets.visible_instance_count = mini(flying.size(), MOST)
	var late: float = Engine.get_physics_interpolation_fraction() * Pellet.STEP
	for i: int in _pellets.visible_instance_count:
		var pellet: Pellet = flying[i]
		var turned: Basis = Basis(Vector3(1, 1, 0).normalized(), pellet.flown * 1.5).scaled(Vector3.ONE * pellet.kind.size)
		_pellets.set_instance_transform(i, Transform3D(turned, pellet.position + pellet.velocity * late))
		var soon: bool = pellet.kind.fuse > 0.0 and pellet.kind.fuse - pellet.age < WARNING
		_pellets.set_instance_color(i, LIT if soon else IRON)
