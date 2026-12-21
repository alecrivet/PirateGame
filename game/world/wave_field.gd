class_name WaveField
extends RefCounted
## Height of the sea at any place and moment. Ships, swimmers and the ocean's shader all use this one formula.

## Direction, wavelength (m) and height (m) of each wave. Longer waves travel faster, as real ones do.
const WAVES: Array[Dictionary] = [
	{"angle": 0.3, "length": 24.0, "height": 0.15},
	{"angle": 1.5, "length": 41.0, "height": 0.20},
	{"angle": -0.7, "length": 67.0, "height": 0.25},
]
const GRAVITY: float = 9.8

static var _waves: Array[Vector4] = _prepare()


static func height(xz: Vector2, time: float) -> float:
	var total: float = 0.0
	for wave: Vector4 in _waves:
		total += wave.z * sin(xz.x * wave.x + xz.y * wave.y - time * wave.w)
	return total


## For the shader: height is the sum of z * sin(x * world_x + y * world_z + w).
## The time part is wrapped here, where numbers are precise, so waves stay smooth in long sessions.
static func shader_waves(time: float) -> Array[Vector4]:
	var result: Array[Vector4] = []
	for wave: Vector4 in _waves:
		result.append(Vector4(wave.x, wave.y, wave.z, -fmod(time * wave.w, TAU)))
	return result


## Call every frame with the time being drawn. The shader needs "uniform vec4 waves[3];".
static func apply_to(material: ShaderMaterial, time: float) -> void:
	material.set_shader_parameter(&"waves", shader_waves(time))


## x and y: direction times radians per meter. z: height. w: radians per second.
static func _prepare() -> Array[Vector4]:
	var prepared: Array[Vector4] = []
	for wave: Dictionary in WAVES:
		var per_meter: float = TAU / float(wave["length"])
		var direction: Vector2 = Vector2.from_angle(wave["angle"]) * per_meter
		prepared.append(Vector4(direction.x, direction.y, wave["height"], sqrt(GRAVITY * per_meter)))
	return prepared
