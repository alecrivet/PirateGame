class_name Matter
extends RefCounted
## Liters of every substance in every place of one thing, and what happens to them.
## No rule here names a substance or a thing: they read its numbers, so a new one needs no code.

## A smaller share of the room than this is gone, or a last drop would take forever.
const TRACE: float = 0.001
## The stat that speeds up how a place empties.
const HURRIED_BY: Dictionary[StringName, StringName] = {&"inside": &"digest", &"body": &"mend"}

var kind: ThingKind
## Liters by place, then substance.
var liters: Dictionary[StringName, Dictionary] = {}


func _init(of_kind: ThingKind) -> void:
	kind = of_kind
	for place: StringName in kind.room:
		liters[place] = {}


## Adds liters. What doesn't fit runs off, everything in proportion. That is all washing is.
## Nothing happens to a thing without such a place: a barrel has no heart to cheer up.
func pour(place: StringName, id: StringName, amount: float) -> void:
	if not SubstanceCatalog.kind(id).lasts.has(place):
		push_error("%s can't be in the place %s" % [id, place])
		return
	if not kind.room.has(place):
		return
	var held: Dictionary = liters[place]
	held[id] = held.get(id, 0.0) + amount
	var sum: float = 0.0
	for each: StringName in held:
		sum += held[each]
	if sum > kind.room[place]:
		for each: StringName in held:
			held[each] *= kind.room[place] / sum


## True if there's nothing anywhere on or in it.
func is_empty() -> bool:
	for place: StringName in liters:
		if not liters[place].is_empty():
			return false
	return true


## The liters of each substance that would go from this to the other to make them equally full
## in this place. Negative goes the other way. Nothing, if either has no such place.
func flow_to(other: Matter, place: StringName) -> Dictionary[StringName, float]:
	var found: Dictionary[StringName, float] = {}
	if not kind.room.has(place) or not other.kind.room.has(place):
		return found
	var room: float = kind.room[place] + other.kind.room[place]
	for held: Dictionary in [liters[place], other.liters[place]]:
		for id: StringName in held:
			found[id] = (liters[place].get(id, 0.0) * other.kind.room[place] - other.liters[place].get(id, 0.0) * kind.room[place]) / room
	return found


## Adds or takes liters that came from a thing it touches. Unlike pour, nothing runs off.
func shift(place: StringName, id: StringName, amount: float) -> void:
	var sum: float = liters[place].get(id, 0.0) + amount
	if sum > 0.000001:
		liters[place][id] = sum
	else:
		liters[place].erase(id)


## Everything dries, digests or fades. Speeds are by place, and 1 normally.
func step(delta: float, speeds: Dictionary[StringName, float], conditions: Conditions) -> void:
	for place: StringName in liters:
		var speed: float = speeds[place] * (conditions.stat(HURRIED_BY[place]) if HURRIED_BY.has(place) else 1.0)
		var held: Dictionary = liters[place]
		for id: StringName in held.keys():
			held[id] -= kind.room[place] / SubstanceCatalog.kind(id).lasts[place] * speed * delta
			if held[id] < TRACE * kind.room[place]:
				held.erase(id)


## What follows from it. It counts how full a thing is, so a small belly needs less rum.
func conditions() -> Conditions:
	var strengths: Dictionary[StringName, float] = {}
	for place: StringName in liters:
		for id: StringName in liters[place]:
			var gives: Dictionary = SubstanceCatalog.kind(id).gives[place]
			for condition: StringName in gives:
				strengths[condition] = strengths.get(condition, 0.0) + gives[condition] * liters[place][id] / kind.room[place]
	var found: Conditions = Conditions.new()
	for id: StringName in strengths:
		var condition: ConditionKind = ConditionCatalog.kind(id)
		var over: float = strengths[id] - condition.from
		if over > 0.0:
			found.levels[id] = mini(ceili(over), condition.most)
	return found
