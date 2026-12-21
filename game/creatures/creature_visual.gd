class_name CreatureVisual
extends Node3D
## Draws one creature: squashed before a leap, stretched during it, and wobbling the rest of the time.

## A part of a model with this name is see-through.
const JELLY: String = "Jelly"
const CLARITY: float = 0.45
## How tall it is at the bottom of its squat, and how long in the air, as a share of its usual size.
const SQUAT: float = 0.5
const STRETCH: float = 1.35
## Meters it goes under after landing.
const DIP: float = 1.0

static var _jelly: StandardMaterial3D = null

var creature: Creature

var _splash: CPUParticles3D = CPUParticles3D.new()
var _yaw: float
## So that neighbors don't wobble together.
var _phase: float
## The moment last drawn.
var _drawn: float = INF


func _init(what: Creature, colors: Array[Color]) -> void:
	creature = what
	_yaw = _wanted_yaw()
	_phase = creature.spot.turn
	var model: Node3D = VoxelModels.create(creature.kind.model)
	model.position.y = -creature.kind.draft
	for part: Node in model.find_children(JELLY):
		(part as MeshInstance3D).material_override = _see_through()
	add_child(model)
	_fill_splash(colors)
	add_child(_splash)


func draw(time: float) -> void:
	var landed: float = creature.start + creature.kind.leap_time
	for moment: float in [creature.start, landed]:
		if _drawn < moment and moment <= time:
			_splash.position = creature.place(moment)
			_splash.restart()
	var passed: float = maxf(time - _drawn, 0.0)
	_drawn = time
	_yaw = lerp_angle(_yaw, _wanted_yaw(), 1.0 - exp(-passed * 8.0))
	var flown: float = creature.flown(time)
	var turned: Basis = Basis(Vector3.UP, _yaw)
	position = creature.place(time)
	if flown > 0.0 and flown < 1.0:
		# Its nose follows the arc, up and then down.
		var climb: float = 4.0 * creature.kind.leap_height * (1.0 - 2.0 * flown)
		var pitch: float = atan2(climb, creature.from.distance_to(creature.to))
		var longer: float = lerpf(SQUAT, STRETCH, smoothstep(0.0, 0.15, flown))
		var thinner: float = 1.0 / sqrt(longer)
		basis = turned * Basis(Vector3.RIGHT, pitch) * Basis.from_scale(Vector3(thinner, thinner, longer))
		return
	var tall: float = 1.0
	if time < creature.start:
		var squat: float = clampf(1.0 - (creature.start - time) / creature.kind.wind_up, 0.0, 1.0)
		tall = lerpf(1.0, SQUAT, smoothstep(0.0, 0.6, squat)) + sin(time * 55.0) * 0.04 * squat
	else:
		# Splashes down flat, goes under, and bounces until it's still. By 5 s it is.
		var since: float = minf(time - landed, 5.0)
		tall = 1.0 - (1.0 - SQUAT) * exp(-since * 2.5) * cos(since * 14.0)
		position.y -= DIP * exp(-since * 3.0) * sin(since * 6.0)
	var wide: float = 1.0 / sqrt(tall)
	var wobble: float = sin(time * 3.5 + _phase) * 0.05
	basis = turned * Basis(Vector3.BACK, sin(time * 1.7 + _phase) * 0.06) \
			* Basis.from_scale(Vector3(wide * (1.0 + wobble), tall * (1.0 - wobble), wide))


## Faces where it leaps. Before that, any way the seed says.
func _wanted_yaw() -> float:
	var along: Vector2 = creature.to - creature.from
	return atan2(-along.x, -along.y) if along != Vector2.ZERO else creature.spot.turn


## Blobs of the water it lives in, which shrink away.
func _fill_splash(colors: Array[Color]) -> void:
	var blob: BoxMesh = BoxMesh.new()
	blob.size = Vector3.ONE * 0.25
	blob.material = VoxelModels.material()
	_splash.mesh = blob
	_splash.top_level = true
	_splash.emitting = false
	_splash.one_shot = true
	_splash.explosiveness = 0.95
	_splash.amount = 48
	_splash.lifetime = 1.2
	_splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_splash.emission_sphere_radius = creature.kind.size / 2.0
	_splash.direction = Vector3.UP
	_splash.spread = 50.0
	_splash.initial_velocity_min = 3.0
	_splash.initial_velocity_max = 8.0
	_splash.gravity = Vector3.DOWN * 14.0
	_splash.scale_amount_min = 0.5
	_splash.scale_amount_max = 1.0
	var shrink: Curve = Curve.new()
	shrink.add_point(Vector2(0.5, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	_splash.scale_amount_curve = shrink
	# All but the darkest.
	var shades: Gradient = Gradient.new()
	shades.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	shades.offsets = [0.0, 0.25, 0.5, 0.75]
	shades.colors = colors.slice(1)
	_splash.color_initial_ramp = shades


static func _see_through() -> StandardMaterial3D:
	if _jelly == null:
		_jelly = VoxelModels.material().duplicate()
		_jelly.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_jelly.albedo_color.a = 0.0
		_jelly.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
		# Drawn twice: first unseen, to find its nearest side, then only that side.
		# Otherwise every step of the voxels shows through the one before it.
		var skin: StandardMaterial3D = VoxelModels.material().duplicate()
		skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		skin.albedo_color.a = 1.0 - CLARITY
		skin.render_priority = 1
		_jelly.next_pass = skin
	return _jelly
