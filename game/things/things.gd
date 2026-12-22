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
	var pairs: Dictionary[Array, bool] = {}
	for id: StringName in all:
		for other: StringName in all[id].touching:
			if other == id or not all.has(other):
				continue
			if all[id].matter.is_empty() and all[other].matter.is_empty():
				continue
			pairs[[id, other] if String(id) < String(other) else [other, id]] = true
	var contacts: Dictionary[StringName, int] = {}
	for pair: Array in pairs:
		for id: StringName in pair:
			contacts[id] = contacts.get(id, 0) + 1
	var moves: Array[Array] = []
	for pair: Array in pairs:
		# Something touched by many splits its share among them, so it never gives more than it has.
		var part: float = share / maxi(contacts[pair[0]], contacts[pair[1]])
		var from: Matter = all[pair[1]].matter
		var into: Matter = all[pair[0]].matter
		for substance: StringName in from.flow_to(into, &"on"):
			moves.append([into, from, substance, from.flow_to(into, &"on")[substance] * part])
	for move: Array in moves:
		(move[0] as Matter).shift(&"on", move[2], move[3])
		(move[1] as Matter).shift(&"on", move[2], -move[3])


## Some conditions reach everyone nearby: a drunk cheers up the crew.
func _give_off(from: StringName, condition: ConditionKind, times: float, given: GivenOff) -> void:
	for gives: ConditionKind.GivesOff in condition.gives_off:
		for id: StringName in all:
			if id != from and all[id].at.distance_to(all[from].at) <= gives.reach:
				given.add(all[from].matter, all[id].matter, condition, gives, gives.liters * times)
