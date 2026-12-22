class_name Voice
extends RefCounted
## Sounds that come out of a pirate, and move along with them.

const MOUTH: Vector3 = Vector3(0.0, 1.5, 0.0)


## Nothing happens without a sound, or if this PC hasn't got that pirate yet.
static func say(pirate: PirateVisual, title: String) -> void:
	if pirate == null or title == "":
		return
	var sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	sound.stream = load("res://assets/sounds/%s.wav" % title)
	sound.volume_linear = Tuning.number("sound.voice_loudness")
	sound.unit_size = Tuning.number("sound.voice_full_distance")
	sound.max_distance = Tuning.number("sound.voice_heard_within")
	sound.position = MOUTH
	sound.finished.connect(sound.queue_free)
	pirate.add_child(sound)
	sound.play()
