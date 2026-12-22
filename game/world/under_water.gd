class_name UnderWater
extends Node3D
## What only shows under water: the water itself, which fills the view, and what drifts in it.

## The camera went under, or came back up.
signal crossed(under: bool)
## The water over the camera lets through light of this color. Warm colors go first, and the deeper the more.
signal tinted(color: Color)

const SHADER: Shader = preload("res://world/under_water.gdshader")
## Meters above the water within which a wave can still cover part of the screen.
const CLOSE: float = 0.35
## Nothing under water shows from farther than this many meters, however clear it is.
const FARTHEST: float = 300.0
## Where things drift: this far ahead of the camera, so that none fills the screen, and this far under the surface.
## In thick water that's closer, at this share of how far you can see, or they'd be hidden.
const AHEAD: float = 7.0
const AHEAD_IN_MURK: float = 0.35
const BELOW: float = 3.0
## Where the bubbles of going under appear, from the camera.
const PLUNGE_AHEAD: float = 2.5
## A biome's own things drift where there is this much of it. Elsewhere it's the plain sea's.
const ENOUGH: float = 0.5
## How much faster warm colors go than the light as a whole.
const WARMTH_LOST: float = 2.4
const PLUNGE: StringName = &"plunge"

var material: ShaderMaterial = ShaderMaterial.new()
## Covers the whole screen. The shader decides for each pixel whether it's under water.
var veil: MeshInstance3D = MeshInstance3D.new()
var is_under: bool = false

var _sea: SeaBiomes
var _colors: SeaColors
## What SeaColors says about the water around the camera.
var _here: Array[Color]
var _tint: Color = Color.WHITE
## Holds everything that drifts, and stays ahead of the camera.
var _ahead: Node3D = Node3D.new()
var _drifting: Dictionary[StringName, CPUParticles3D] = {}
var _plunge: CPUParticles3D


func _init(sea: SeaBiomes) -> void:
	_sea = sea
	_colors = SeaColors.new(sea)
	material.shader = SHADER
	material.set_shader_parameter(&"farthest", FARTHEST)
	material.set_shader_parameter(&"tint", _tint)
	# Names over people's heads are see-through too, and must stay readable.
	material.render_priority = Material.RENDER_PRIORITY_MIN
	var screen: QuadMesh = QuadMesh.new()
	screen.size = Vector2(2.0, 2.0)
	screen.material = material
	veil.mesh = screen
	veil.custom_aabb = AABB(Vector3.ONE * -10000.0, Vector3.ONE * 20000.0)
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	veil.visible = false
	add_child(veil)
	_ahead.visible = false
	add_child(_ahead)


## Shows what a camera sees here, with the water drawn at this height.
func show_at(eye: Vector3, surface: float) -> void:
	veil.visible = eye.y < surface + CLOSE
	material.set_shader_parameter(&"at_surface", absf(eye.y - surface) < CLOSE)
	if (eye.y < surface) != is_under:
		is_under = not is_under
		crossed.emit(is_under)
	var color: Color = Color.WHITE
	if is_under:
		_here = _colors.at(Vector2(eye.x, eye.z))
		color = tint_of(_here, surface - eye.y)
	if color != _tint:
		_tint = color
		material.set_shader_parameter(&"tint", color)
		tinted.emit(color)


## What this many meters of water with these colors leaves of white light, not counting that it gets darker.
static func tint_of(colors: Array[Color], depth: float) -> Color:
	var water: Color = colors[SeaColors.ACROSS]
	var brightest: float = maxf(water.r, maxf(water.g, water.b))
	var lost: float = depth / SeaColors.light_depth(colors) * WARMTH_LOST
	return Color(pow(water.r / brightest, lost), pow(water.g / brightest, lost), pow(water.b / brightest, lost))


## Keeps things drifting ahead of the camera, and makes bubbles when it goes under.
func drift(camera: Camera3D) -> void:
	var eye: Vector3 = camera.global_position
	if is_under and not _ahead.visible and not is_instance_valid(_plunge):
		_plunge = EffectCatalog.create(PLUNGE)
		_plunge.position += eye - camera.global_basis.z * PLUNGE_AHEAD
		add_child(_plunge)
		_plunge.emitting = true
	_ahead.visible = is_under
	var wanted: Array[StringName] = []
	if is_under:
		wanted = _drift_at(Vector2(eye.x, eye.z))
		_ahead.position = eye - camera.global_basis.z * minf(AHEAD, SeaColors.sight(_here) * AHEAD_IN_MURK)
		_ahead.position.y = minf(_ahead.position.y, -BELOW)
	for id: StringName in wanted:
		if not _drifting.has(id):
			_drifting[id] = _add(id)
	for id: StringName in _drifting:
		if _drifting[id].emitting != (id in wanted):
			_drifting[id].emitting = id in wanted


func drifting() -> Array[StringName]:
	return _drifting.keys().filter(func(id: StringName) -> bool: return _drifting[id].emitting)


func _drift_at(place: Vector2) -> Array[StringName]:
	var found: Array[StringName] = []
	for biome: SeaBiome in _sea.biomes():
		if _sea.amount(biome.id, place) >= ENOUGH:
			found.append_array(biome.drift)
	return found if not found.is_empty() else SeaBiomeCatalog.plain().drift


func _add(id: StringName) -> CPUParticles3D:
	var made: CPUParticles3D = EffectCatalog.create(id)
	# They belong to the water, not to the camera.
	made.local_coords = false
	# There from the first moment, as they were before anyone came to look.
	made.preprocess = made.lifetime
	made.emitting = false
	_ahead.add_child(made)
	return made
