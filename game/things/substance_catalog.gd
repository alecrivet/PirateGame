class_name SubstanceCatalog
extends RefCounted
## Every substance in the game, read from data/substances.json and checked for mistakes.

const PATH: String = "res://data/substances.json"
## What ConditionWorld watches for.
const SOURCES: Array[String] = ["swimming", "falling", "helping"]

static var _kinds: Dictionary[StringName, SubstanceKind] = {}


static func kinds() -> Dictionary[StringName, SubstanceKind]:
	if _kinds.is_empty():
		_load()
	return _kinds


## Null if there is no such substance.
static func kind(id: StringName) -> SubstanceKind:
	return kinds().get(id)


## Returns the first mistake, or "".
static func check_text(text: String) -> String:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return "substances.json is not valid JSON (line %d: %s)" % [json.get_error_line() + 1, json.get_error_message()]
	if not json.data is Dictionary:
		return "substances.json must hold a list of named substances"
	for id: String in json.data:
		var issue: String = _problem(json.data[id])
		if issue != "":
			return "substances.json: \"%s\"%s" % [id, issue]
	return ""


## Checks liters of substances that go to this place, such as {"rum": 0.33}. Continues a sentence.
static func problem_with_liters(liters: Variant, place: StringName) -> String:
	if not liters is Dictionary or (liters as Dictionary).is_empty():
		return " must list substances and liters"
	for id: String in liters:
		if kind(StringName(id)) == null:
			return ": there is no substance called \"%s\"" % id
		if not kind(StringName(id)).lasts.has(place):
			return ": \"%s\" can't be in the place \"%s\"" % [id, place]
		if not liters[id] is float or liters[id] <= 0.0:
			return ": \"%s\" must be a number of liters above 0" % id
	return ""


## What conditions give off must be a substance that can go there. Returns the first mistake, or "".
static func problem_with_gives_off(conditions: Array[ConditionKind]) -> String:
	for condition: ConditionKind in conditions:
		for gives: ConditionKind.GivesOff in condition.gives_off:
			if kind(gives.substance) == null or not kind(gives.substance).lasts.has(gives.to):
				return "conditions.json: \"%s\": no substance \"%s\" can be in the place \"%s\"" % [
						condition.id, gives.substance, gives.to]
	return problem_with_rings(kinds().values(), conditions)


## A substance may pass itself on, because echoes get quieter. Two that make each other would never stop.
static func problem_with_rings(substances: Array, conditions: Array[ConditionKind]) -> String:
	# Which substances each one leads to, through the conditions it gives.
	var leads: Dictionary[StringName, Array] = {}
	for substance: SubstanceKind in substances:
		for condition: ConditionKind in conditions:
			if substance.gives.values().any(func(gives: Dictionary) -> bool: return gives.has(condition.id)):
				for gives: ConditionKind.GivesOff in condition.gives_off:
					if gives.substance != substance.id:
						leads.get_or_add(substance.id, []).append(gives.substance)
	for start: StringName in leads:
		var seen: Dictionary[StringName, bool] = {}
		var next: Array = leads[start].duplicate()
		while not next.is_empty():
			var id: StringName = next.pop_back()
			if id == start:
				return "substances.json: \"%s\" leads back to itself through another substance, so it could go on forever" % start
			if not seen.has(id):
				seen[id] = true
				next.append_array(leads.get(id, []))
	return ""


## Continues a sentence that starts with the substance's name.
static func _problem(substance: Variant) -> String:
	if not substance is Dictionary:
		return " must be a list of places"
	var settings: Dictionary = substance
	var places: int = 0
	for key: String in settings:
		if key == "from":
			continue
		if not StringName(key) in ThingCatalog.PLACES:
			return ": there is no place called \"%s\"" % key
		places += 1
		var issue: String = _problem_in_place(settings[key])
		if issue != "":
			return ": \"%s\"%s" % [key, issue]
	if places == 0:
		return " can't be anywhere"
	if settings.has("from"):
		if not settings["from"] is Dictionary:
			return ": \"from\" must list sources and places"
		for source: String in settings["from"]:
			if not source in SOURCES:
				return ": it can't come from \"%s\"" % source
			if not settings["from"][source] is String or settings["from"][source] == "from" or not settings.has(settings["from"][source]):
				return ": it can't go to \"%s\"" % settings["from"][source]
	return ""


static func _problem_in_place(place: Variant) -> String:
	if not place is Dictionary or place.size() != 2 or not place.has("lasts") or not place.has("gives"):
		return " must have \"lasts\" and \"gives\", and nothing else"
	# Nothing stays forever, because every chain must end.
	if not place["lasts"] is float or place["lasts"] <= 0.0:
		return ": \"lasts\" must be a number of seconds above 0"
	if not place["gives"] is Dictionary:
		return ": \"gives\" must be a list of conditions"
	for condition: String in place["gives"]:
		if ConditionCatalog.kind(StringName(condition)) == null:
			return ": there is no condition called \"%s\"" % condition
		if not place["gives"][condition] is float or place["gives"][condition] <= 0.0:
			return ": \"%s\" must be a number above 0" % condition
	return ""


static func _load() -> void:
	var text: String = FileAccess.get_file_as_string(PATH)
	var issue: String = check_text(text)
	if issue == "":
		_read(JSON.parse_string(text))
		issue = problem_with_gives_off(ConditionCatalog.kinds().values())
	var echo: float = Tuning.number("matter.echo")
	if issue == "" and (echo <= 0.0 or echo >= 1.0):
		issue = "matter.json: \"echo\" must be above 0 and below 1, or a choir never ends"
	if issue != "":
		printerr("Substances: ", issue)
		(Engine.get_main_loop() as SceneTree).quit(1)


static func _read(all: Dictionary) -> void:
	for id: String in all:
		var found: SubstanceKind = SubstanceKind.new()
		found.id = StringName(id)
		for place: StringName in ThingCatalog.PLACES:
			if all[id].has(String(place)):
				found.lasts[place] = all[id][String(place)]["lasts"]
				var gives: Dictionary[StringName, float] = {}
				for condition: String in all[id][String(place)]["gives"]:
					gives[StringName(condition)] = all[id][String(place)]["gives"][condition]
				found.gives[place] = gives
		for source: String in all[id].get("from", {}):
			found.sources[StringName(source)] = StringName(all[id]["from"][source])
		_kinds[found.id] = found
