class_name Things
extends RefCounted
## Everything that can be affected and affect others: players and the sections of ships' decks now,
## creatures or icebergs when they're added. Plain rules, so tests and simulations use them without a game.

class Thing:
	extends RefCounted
	var matter: Matter
	var conditions: Conditions = Conditions.new()
	## In the world. Far from everything until someone says otherwise.
	var at: Vector3 = Vector3.INF
	## Tells where it is now.
	var where: Callable
	## What it's touching. Saying it from either side is enough.
	var touching: Array[StringName] = []

var all: Dictionary[StringName, Thing] = {}


## The permanent id must be unlike any other thing's, such as "player/3".
func add(id: StringName, kind: StringName) -> Thing:
	var thing: Thing = Thing.new()
	thing.matter = Matter.new(ThingCatalog.kind(kind))
	all[id] = thing
	return thing


func step(delta: float, speeds: Dictionary[StringName, float]) -> void:
	_rub(minf(speeds[&"contact"] * delta, 1.0))
	# All of them give off what they had at the start of the step, so their order never matters.
	var given: GivenOff = GivenOff.new()
	for id: StringName in all:
		for condition: StringName in all[id].conditions.levels:
			_give_off(id, ConditionCatalog.kind(condition), all[id].conditions.level(condition) * delta, given)
	given.arrive()
	for thing: Thing in all.values():
		if not thing.matter.is_empty():
			thing.matter.step(delta, speeds, thing.conditions)
	for thing: Thing in all.values():
		if not thing.matter.is_empty():
			thing.conditions = thing.matter.conditions()
		elif not thing.conditions.levels.is_empty():
			thing.conditions = Conditions.new()


## Things that touch share what's on them, so each pair gets equally full, this share of the way.
## All of it is worked out before any moves, so the order never matters.
func _rub(share: float) -> void:
	# Each pair once, whichever of them said it.
	var pairs: Dictionary[StringName, Dictionary] = {}
	var contacts: Dictionary[StringName, int] = {}
	for id: StringName in all:
		var clean: bool = all[id].matter.is_empty()
		for other: StringName in all[id].touching:
			if other == id or not all.has(other) or (clean and all[other].matter.is_empty()):
				continue
			if pairs.has(other) and pairs[other].has(id):
				continue
			var mine: Dictionary = pairs.get_or_add(id, {})
			if not mine.has(other):
				mine[other] = true
				contacts[id] = contacts.get(id, 0) + 1
				contacts[other] = contacts.get(other, 0) + 1
	var moves: Array[Array] = []
	for id: StringName in pairs:
		for other: StringName in pairs[id]:
			# Something touched by many splits its share among them, so it never gives more than it has.
			var part: float = share / maxi(contacts[id], contacts[other])
			var flow: Dictionary[StringName, float] = all[id].matter.flow_to(all[other].matter, &"on")
			for substance: StringName in flow:
				moves.append([all[id].matter, all[other].matter, substance, flow[substance] * part])
	for move: Array in moves:
		(move[0] as Matter).shift(&"on", move[2], -move[3])
		(move[1] as Matter).shift(&"on", move[2], move[3])


## Some conditions reach everyone nearby: a drunk cheers up the crew.
func _give_off(from: StringName, condition: ConditionKind, times: float, given: GivenOff) -> void:
	for gives: ConditionKind.GivesOff in condition.gives_off:
		var listeners: Array[Matter] = []
		for id: StringName in all:
			var other: Thing = all[id]
			if id != from and other.matter.kind.room.has(gives.to) and other.at.distance_to(all[from].at) <= gives.reach:
				listeners.append(other.matter)
		given.add(listeners, gives, gives.liters * times, GivenOff.passed_on(all[from].matter, condition, gives.substance))
