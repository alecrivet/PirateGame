class_name Things
extends RefCounted
## Everything that can be affected and affect others: players now, and ships, creatures or icebergs
## when they're added. Plain rules, so tests and simulations use them without a game.

class Thing:
	extends RefCounted
	var matter: Matter
	var conditions: Conditions = Conditions.new()
	## In the world. Far from everything until someone says otherwise.
	var at: Vector3 = Vector3.INF
	## Tells where it is now.
	var where: Callable

var all: Dictionary[StringName, Thing] = {}


## The permanent id must be unlike any other thing's, such as "player/3".
func add(id: StringName, kind: StringName) -> Thing:
	var thing: Thing = Thing.new()
	thing.matter = Matter.new(ThingCatalog.kind(kind))
	all[id] = thing
	return thing


func step(delta: float, speeds: Dictionary[StringName, float]) -> void:
	# All of them give off what they had at the start of the step, so their order never matters.
	var given: GivenOff = GivenOff.new()
	for id: StringName in all:
		for condition: StringName in all[id].conditions.levels:
			_give_off(id, ConditionCatalog.kind(condition), all[id].conditions.level(condition) * delta, given)
	given.arrive()
	for thing: Thing in all.values():
		thing.matter.step(delta, speeds, thing.conditions)
	for thing: Thing in all.values():
		thing.conditions = thing.matter.conditions()


## Some conditions reach everyone nearby: a drunk cheers up the crew.
func _give_off(from: StringName, condition: ConditionKind, times: float, given: GivenOff) -> void:
	for gives: ConditionKind.GivesOff in condition.gives_off:
		for id: StringName in all:
			if id != from and all[id].at.distance_to(all[from].at) <= gives.reach:
				given.add(all[from].matter, all[id].matter, condition, gives, gives.liters * times)
