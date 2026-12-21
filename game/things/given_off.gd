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

## By listener, then place and substance.
var _arriving: Dictionary[Matter, Dictionary] = {}


func add(giver: Matter, listener: Matter, condition: ConditionKind, gives: ConditionKind.GivesOff, liters: float) -> void:
	if not listener.kind.room.has(gives.to):
		return
	var all: Dictionary = _arriving.get_or_add(listener, {})
	var found: Arriving = all.get_or_add([gives.to, gives.substance], Arriving.new())
	var singer: float = _passed_on(giver, condition, gives.substance)
	if singer < 0.0:
		found.liters += liters
	else:
		found.echoed += liters
		found.ceiling = maxf(found.ceiling, singer * Tuning.number("matter.echo"))


func arrive() -> void:
	for listener: Matter in _arriving:
		for key: Array in _arriving[listener]:
			var found: Arriving = _arriving[listener][key]
			var held: float = listener.liters[key[0]].get(key[1], 0.0)
			var room: float = listener.kind.room[key[0]]
			var liters: float = found.liters + clampf(found.ceiling * room - held, 0.0, found.echoed)
			if liters > 0.0:
				listener.pour(key[0], key[1], liters)


## How full the giver is of this substance, if that is what gave it the condition. -1 if it made it itself.
func _passed_on(giver: Matter, condition: ConditionKind, substance: StringName) -> float:
	var fullest: float = -1.0
	var gives: Dictionary[StringName, Dictionary] = SubstanceCatalog.kind(substance).gives
	for place: StringName in giver.liters:
		if giver.liters[place].has(substance) and gives.has(place) and gives[place].has(condition.id):
			fullest = maxf(fullest, giver.liters[place][substance] / giver.kind.room[place])
	return fullest
