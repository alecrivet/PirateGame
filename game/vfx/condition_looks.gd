class_name ConditionLooks
extends RefCounted
## Keeps what one thing shows and sounds like in step with what's the matter with it.


## shown is this thing's effects by condition, kept by the caller. Everything goes on the node "on".
static func show_on(shown: Dictionary, on: Node3D, conditions: Conditions, thing: StringName, size: float = 1.0) -> void:
	for condition: StringName in shown.keys():
		if not conditions.levels.has(condition):
			(shown[condition] as Node).queue_free()
			shown.erase(condition)
	for condition: StringName in conditions.levels:
		var kind: ConditionKind = ConditionCatalog.kind(condition)
		if not shown.has(condition):
			var made: CPUParticles3D = EffectCatalog.create(kind.look, size)
			var sound: Dictionary = EffectCatalog.sound(kind.look)
			if not sound.is_empty():
				made.add_child(ConditionVoice.new(sound, thing, size))
			shown[condition] = made
			on.add_child(made)
		var voice: ConditionVoice = (shown[condition] as Node).get_node_or_null(^"Voice") as ConditionVoice
		if voice != null:
			voice.set_level(conditions.level(condition), kind.most)
