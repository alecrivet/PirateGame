class_name Conditions
extends RefCounted
## What is the matter with one thing: a player now, and anything else that gets one of these later.
## Levels wear off one at a time. That needs only the time, so every PC agrees without messages.

## For each condition, its level and when that level wears off.
var _levels: Dictionary[StringName, int] = {}
var _ends: Dictionary[StringName, float] = {}


## 0 if it doesn't have this condition.
func level(id: StringName, now: float) -> int:
	if not _levels.has(id):
		return 0
	return maxi(_levels[id] - _worn_off(id, now), 0)


## Seconds until the current level wears off.
func remaining(id: StringName, now: float) -> float:
	if level(id, now) == 0:
		return 0.0
	return _ends[id] + _worn_off(id, now) * ConditionCatalog.kind(id).seconds - now


## Everything the matter right now.
func current(now: float) -> Array[StringName]:
	var found: Array[StringName] = []
	for id: StringName in _levels:
		if level(id, now) > 0:
			found.append(id)
	return found


## Adds levels, or takes them away. Adding starts the time again.
func change(id: StringName, by: int, now: float) -> void:
	var kind: ConditionKind = ConditionCatalog.kind(id)
	var before: int = level(id, now)
	var after: int = clampi(before + by, 0, kind.most)
	if after == 0:
		_levels.erase(id)
		_ends.erase(id)
		return
	_ends[id] = now + (kind.seconds if by > 0 else remaining(id, now))
	_levels[id] = after
	if before == 0:
		for other: StringName in kind.lowers:
			change(other, -kind.lowers[other], now)


func change_all(changes: Dictionary[StringName, int], now: float) -> void:
	for id: StringName in changes:
		change(id, changes[id], now)


## One of the Stats, with every condition counted.
func stat(name: StringName, now: float) -> float:
	var value: float = Stats.usual(name)
	for id: StringName in _levels:
		var stats: Dictionary[StringName, float] = ConditionCatalog.kind(id).stats
		if stats.has(name):
			value = Stats.combine(name, value, stats[name], level(id, now))
	return value


## For messages and saves: each condition's level and when it wears off.
func to_data() -> Dictionary:
	var data: Dictionary = {}
	for id: StringName in _levels:
		data[String(id)] = [_levels[id], _ends[id]]
	return data


## Leaves out conditions this game doesn't know, as an older save may have.
static func from_data(data: Dictionary) -> Conditions:
	var made: Conditions = Conditions.new()
	for id: String in data:
		if ConditionCatalog.kind(StringName(id)) != null:
			made._levels[StringName(id)] = int(data[id][0])
			made._ends[StringName(id)] = float(data[id][1])
	return made


## How many levels have worn off since the last change.
func _worn_off(id: StringName, now: float) -> int:
	return maxi(floori((now - _ends[id]) / ConditionCatalog.kind(id).seconds) + 1, 0)
