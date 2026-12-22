class_name SeaSound
extends AudioStreamPlayer
## The sound of the waves. It's all around the listener, and softer the higher up they are.

## Set up in default_bus_layout.tres, with a filter that takes away high sounds.
const BUS: StringName = &"Sea"


static func loudness(height: float) -> float:
	return lerpf(Tuning.number("sound.waves_loudness"), Tuning.number("sound.waves_loudness_high_up"),
			clampf(height / Tuning.number("sound.waves_fade_height"), 0.0, 1.0))


func _ready() -> void:
	# The file itself says that it repeats; see art/sounds.py.
	stream = load("res://assets/sounds/waves.wav")
	volume_linear = loudness(0.0)
	bus = BUS
	(AudioServer.get_bus_effect(AudioServer.get_bus_index(BUS), 0) as AudioEffectLowPassFilter).cutoff_hz = Tuning.number("sound.muffled_above_hz")
	play()


## Sounds as it does to someone with their head under water.
func muffle(under: bool) -> void:
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(BUS), 0, under)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	volume_linear = loudness(camera.global_position.y if camera != null else 0.0)
