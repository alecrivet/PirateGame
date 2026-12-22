class_name GivenOff
extends RefCounted
## What conditions give off in one step. It all arrives together, so the order never matters.
##
## Passing something on is an echo: when what a condition gives off is what gave the condition, it can only
## fill a listener to a share of how full the singer is. So however many there are, a choir runs down.

class Arriving:
	extends RefCounted
	var liters: float = 0.0
	var echoed: float = 0.0
	## The fullest an echo can make the listener.
	var ceiling: float = 0.0

## By place and substance, then listener.
var _arriving: Dictionary[Array, Dictionary] = {}


## One giver, and everyone who hears it. The singer is how full the giver is, as passed_on() tells.
func add(listeners: Array[Matter], gives: ConditionKind.GivesOff, liters: float, singer: float) -> void:
	var by_listener: Dictionary = _arriving.get_or_add([gives.to, gives.substance], {})
	var ceiling: float = singer * Tuning.number("matter.echo")
	for listener: Matter in listeners:
		var found: Arriving = by_listener.get(listener)
		if found == null:
			found = Arriving.new()
			by_listener[listener] = found
		if singer < 0.0:
			found.liters += liters
		else:
			found.echoed += liters
			found.ceiling = maxf(found.ceiling, ceiling)


func arrive() -> void:
	for key: Array in _arriving:
		for listener: Matter in _arriving[key]:
			var found: Arriving = _arriving[key][listener]
			var held: float = listener.liters[key[0]].get(key[1], 0.0)
			var room: float = listener.kind.room[key[0]]
			var liters: float = found.liters + clampf(found.ceiling * room - held, 0.0, found.echoed)
			if liters > 0.0:
				listener.pour(key[0], key[1], liters)


## How full the giver is of this substance, if that is what gave it the condition. -1 if it made it itself.
static func passed_on(giver: Matter, condition: ConditionKind, substance: StringName) -> float:
	var fullest: float = -1.0
	var gives: Dictionary[StringName, Dictionary] = SubstanceCatalog.kind(substance).gives
	for place: StringName in giver.liters:
		if giver.liters[place].has(substance) and gives.has(place) and gives[place].has(condition.id):
			fullest = maxf(fullest, giver.liters[place][substance] / giver.kind.room[place])
	return fullest
