class_name DayLook
extends RefCounted
## How the sky and light look at one hour of the day. Only rules, nothing on screen: DayNight draws it.

## The sun passes this many degrees south of straight overhead.
const SOUTH_TILT: float = 25.0

const DAY_TOP: Color = Color(0.22, 0.47, 0.84)
const DAY_HORIZON: Color = Color(0.68, 0.82, 0.92)
const DAY_SHADE: Color = Color(0.72, 0.84, 1.0)
const DUSK_TOP: Color = Color(0.25, 0.27, 0.5)
const DUSK_HORIZON: Color = Color(0.96, 0.52, 0.28)
const DUSK_SHADE: Color = Color(0.9, 0.7, 0.75)
const NIGHT_TOP: Color = Color(0.015, 0.025, 0.07)
const NIGHT_HORIZON: Color = Color(0.06, 0.1, 0.2)
const NIGHT_SHADE: Color = Color(0.5, 0.65, 1.0)

const SUN_HIGH: Color = Color(1.0, 0.96, 0.88)
const SUN_LOW: Color = Color(1.0, 0.58, 0.3)
const MOON: Color = Color(0.68, 0.79, 1.0)

## Points at the sun. The moon is always exactly opposite.
var to_sun: Vector3
var sun_energy: float
var sun_color: Color
var moon_energy: float
var moon_color: Color = MOON
var sky_top: Color
var sky_horizon: Color
## Light that reaches everything, even in shadow.
var shade_color: Color
var shade_energy: float
## 0 when stars are hidden, 1 when they are brightest.
var stars: float


## East is +X and north is -Z. The sun rises at 6:00 and sets at 18:00.
static func at(hour: float) -> DayLook:
	var look: DayLook = DayLook.new()
	var angle: float = (hour - 6.0) / 24.0 * TAU
	var tilt: float = deg_to_rad(SOUTH_TILT)
	look.to_sun = Vector3(cos(angle), sin(angle) * cos(tilt), sin(angle) * sin(tilt))
	var height: float = look.to_sun.y

	var day: float = smoothstep(-0.05, 0.35, height)
	var night: float = 1.0 - smoothstep(-0.3, 0.05, height)
	look.sky_top = _mix(DAY_TOP, DUSK_TOP, NIGHT_TOP, day, night)
	look.sky_horizon = _mix(DAY_HORIZON, DUSK_HORIZON, NIGHT_HORIZON, day, night)
	look.stars = smoothstep(0.3, 1.0, night)

	look.sun_energy = Tuning.number("world.sun_strength") * smoothstep(0.0, 0.3, height)
	look.sun_color = SUN_LOW.lerp(SUN_HIGH, smoothstep(0.05, 0.5, height))
	look.moon_energy = Tuning.number("world.moon_strength") * smoothstep(0.0, 0.3, -height)

	look.shade_color = _mix(DAY_SHADE, DUSK_SHADE, NIGHT_SHADE, day, night)
	var least: float = Tuning.number("world.night_light")
	var brightness: float = lerpf(least, maxf(least, Tuning.number("world.day_light")), 1.0 - night)
	look.shade_energy = brightness / look.shade_color.get_luminance()
	return look


## The line the sun, moon and stars turn around.
static func axis() -> Vector3:
	var tilt: float = deg_to_rad(SOUTH_TILT)
	return Vector3(0.0, -sin(tilt), cos(tilt))


## Points at whichever of the sun and moon is up.
func to_light() -> Vector3:
	return to_sun if to_sun.y > 0.0 else -to_sun


## Its light as red, green and blue for a shader, which counts in even steps of brightness.
func direct_light() -> Vector3:
	return sun_light() + _linear(moon_color, moon_energy)


func sun_light() -> Vector3:
	return _linear(sun_color, sun_energy)


## The same for the light that reaches everything.
func shade_light() -> Vector3:
	return _linear(shade_color, shade_energy)


static func _linear(color: Color, energy: float) -> Vector3:
	var even: Color = color.srgb_to_linear()
	return Vector3(even.r, even.g, even.b) * energy


## How bright a white wall in shadow looks. Players must still see at night, so this has a minimum.
func shade_brightness() -> float:
	return shade_energy * shade_color.get_luminance()


## Whatever isn't day or night is dawn or dusk.
static func _mix(day_color: Color, dusk_color: Color, night_color: Color, day: float, night: float) -> Color:
	return dusk_color.lerp(day_color, day).lerp(night_color, night)
