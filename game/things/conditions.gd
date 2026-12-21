class_name Conditions
extends RefCounted
## What is the matter with one thing, as players see it. It follows from the thing's Matter.

## Only what it has, each at least 1.
var levels: Dictionary[StringName, int] = {}


## 0 if it doesn't have this condition.
func level(id: StringName) -> int:
	return levels.get(id, 0)


## Everything the matter right now.
func current() -> Array[StringName]:
	return levels.keys()


## One of the Stats, with every condition counted.
func stat(name: StringName) -> float:
	var value: float = Stats.usual(name)
	for id: StringName in levels:
		var stats: Dictionary[StringName, float] = ConditionCatalog.kind(id).stats
		if stats.has(name):
			value = Stats.combine(name, value, stats[name], levels[id])
	return value


func to_data() -> Dictionary:
	var data: Dictionary = {}
	for id: StringName in levels:
		data[String(id)] = levels[id]
	return data


## Leaves out conditions this game doesn't know.
static func from_data(data: Dictionary) -> Conditions:
	var made: Conditions = Conditions.new()
	for id: String in data:
		if ConditionCatalog.kind(StringName(id)) != null:
			made.levels[StringName(id)] = int(data[id])
	return made
