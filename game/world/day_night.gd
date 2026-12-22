class_name DayNight
extends Node3D
## The sun, moon and sky. Everyone's follows the shared clock, so all players see the same time of day.

## The sky and light look different now.
signal changed(look: DayLook)

const SKY_SHADER: Shader = preload("res://world/sky.gdshader")
## The sky is redrawn when this much game time has passed: about four times a second.
const REDRAW_HOURS: float = 0.005
const SHADOW_DISTANCE: float = 150.0

## Follows this clock. Without one, call show_hour() instead.
var clock: NetClock
## Holds the sky at one hour, for screenshots. Below zero, time runs as usual.
var fixed_hour: float = -1.0
var shown_hour: float = -1.0
var sun: DirectionalLight3D = DirectionalLight3D.new()
var moon: DirectionalLight3D = DirectionalLight3D.new()

var _environment: Environment = Environment.new()
var _sky: ShaderMaterial = ShaderMaterial.new()
var _look: DayLook
var _tint: Color = Color.WHITE


## The hour of the day, from 0 up to 24, at a shared game time in seconds.
static func hour(time: float) -> float:
	var hours: float = time / (Tuning.number("world.day_minutes") * 60.0) * 24.0
	return fposmod(Tuning.number("world.start_hour") + hours, 24.0)


func _ready() -> void:
	for light: DirectionalLight3D in [sun, moon]:
		light.shadow_enabled = true
		light.directional_shadow_max_distance = SHADOW_DISTANCE
		add_child(light)
	_sky.shader = SKY_SHADER
	_sky.set_shader_parameter(&"axis", DayLook.axis())
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = Sky.new()
	_environment.sky.sky_material = _sky
	_environment.sky.radiance_size = Sky.RADIANCE_SIZE_256
	_environment.sky.process_mode = Sky.PROCESS_MODE_REALTIME
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.fog_enabled = true
	_environment.fog_density = 0.0008
	# The sky already fades to the fog's color at the horizon.
	_environment.fog_sky_affect = 0.0
	var holder: WorldEnvironment = WorldEnvironment.new()
	holder.environment = _environment
	add_child(holder)
	_follow()


func _process(_delta: float) -> void:
	_follow()


func show_hour(new_hour: float) -> void:
	shown_hour = new_hour
	var look: DayLook = DayLook.at(new_hour)
	_look = look
	_aim(sun, look.to_sun, look.sun_energy)
	_aim(moon, -look.to_sun, look.moon_energy)
	_color_lights()
	_environment.ambient_light_energy = look.shade_energy
	_environment.fog_light_color = look.sky_horizon
	_sky.set_shader_parameter(&"top_color", look.sky_top)
	_sky.set_shader_parameter(&"horizon_color", look.sky_horizon)
	_sky.set_shader_parameter(&"to_sun", look.to_sun)
	_sky.set_shader_parameter(&"sun_color", look.sun_color)
	_sky.set_shader_parameter(&"moon_color", look.moon_color)
	_sky.set_shader_parameter(&"stars", look.stars)
	changed.emit(look)


## Colors all light, as the water over the camera does. White changes nothing.
func tint(color: Color) -> void:
	_tint = color
	_color_lights()


func _color_lights() -> void:
	sun.light_color = _look.sun_color * _tint
	moon.light_color = _look.moon_color * _tint
	_environment.ambient_light_color = _look.shade_color * _tint


func _follow() -> void:
	var now: float = fixed_hour
	if now < 0.0:
		if clock == null:
			return
		now = hour(clock.render_time())
	if absf(now - shown_hour) >= REDRAW_HOURS:
		show_hour(now)


func _aim(light: DirectionalLight3D, toward: Vector3, energy: float) -> void:
	light.basis = Basis.looking_at(-toward, Vector3.BACK)
	light.light_energy = energy
	light.visible = energy > 0.0
