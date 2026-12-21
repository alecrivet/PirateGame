class_name ConditionVoice
extends AudioStreamPlayer3D
## What a condition sounds like on one thing: a loop, on a note of the thing's own.
## Only ConditionLooks starts and stops it, so a better singer can take its place.

var _loudness: float


## The sound is from effects.json. Size is how many times bigger than a pirate the thing sounds.
func _init(sound: Dictionary, thing: StringName, size: float) -> void:
	name = "Voice"
	stream = load(EffectCatalog.SOUND % sound["name"])
	var notes: Array = sound["notes"]
	# The same on every PC, because the id is.
	pitch_scale = pow(2.0, notes[String(thing).hash() % notes.size()] / 12.0)
	unit_size = sound["full_distance"] * size
	max_distance = sound["heard_within"] * size
	_loudness = sound["loudness"]
	autoplay = true


## Quieter at a low level.
func set_level(level: int, most: int) -> void:
	volume_linear = _loudness * (0.5 + 0.5 * level / most)
