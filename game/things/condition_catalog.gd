class_name ConditionCatalog
extends RefCounted
## Every condition in the game, read from data/conditions.json and checked for mistakes.

const PATH: String = "res://data/conditions.json"
## What ConditionWorld watches for.
const SOURCES: Array[String] = ["swimming"]
const REQUIRED: Array[String] = ["name", "about", "seconds", "most", "look", "stats"]
const OPTIONAL: Array[String] = ["from", "lowers"]

static var _kinds: Dictionary[StringName, ConditionKind] = {}


static func kinds() -> Dictionary[StringName, ConditionKind]:
	if _kinds.is_empty():
		_load()
	return _kinds


## Null if there is no such condition.
static func kind(id: StringName) -> ConditionKind:
	return kinds().get(id)


## Returns the first mistake, or "".
static func check_text(text: String) -> String:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return "conditions.json is not valid JSON (line %d: %s)" % [json.get_error_line() + 1, json.get_error_message()]
	if not json.data is Dictionary:
		return "conditions.json must hold a list of named conditions"
	var found: Dictionary = json.data
	for id: String in found:
		var issue: String = _problem(found[id], found, id)
		if issue != "":
			return "conditions.json: \"%s\"%s" % [id, issue]
	return ""


## Checks a list of levels to add or take away, such as {"drunk": 1}. Continues a sentence.
static func problem_with_changes(changes: Variant, known: Dictionary) -> String:
	if not changes is Dictionary or (changes as Dictionary).is_empty():
		return " must list conditions and levels"
	for id: String in changes:
		if not known.has(id):
			return ": there is no condition called \"%s\"" % id
		if not changes[id] is float or changes[id] == 0.0 or changes[id] != floorf(changes[id]):
			return ": \"%s\" must be a whole number, and not 0" % id
	return ""


## Continues a sentence that starts with the condition's name.
static func _problem(condition: Variant, all: Dictionary, id: String) -> String:
	if not condition is Dictionary:
		return " must be a list of settings"
	var settings: Dictionary = condition
	for key: String in REQUIRED:
		if not settings.has(key):
			return " has no \"%s\"" % key
	for key: String in settings:
		if not key in REQUIRED and not key in OPTIONAL:
			return " has an unknown setting called \"%s\"" % key
	for key: String in ["name", "about"]:
		if not settings[key] is String:
			return ": \"%s\" must be text" % key
	if not settings["seconds"] is float or settings["seconds"] <= 0.0:
		return ": \"seconds\" must be a number above 0"
	if not settings["most"] is float or settings["most"] < 1.0 or settings["most"] != floorf(settings["most"]):
		return ": \"most\" must be a whole number, at least 1"
	if not settings["look"] is String or not EffectCatalog.has(StringName(settings["look"])):
		return ": there is no effect called \"%s\"" % settings["look"]
	if settings.has("from") and not settings["from"] in SOURCES:
		return ": nothing can cause it called \"%s\"" % settings["from"]
	if not settings["stats"] is Dictionary:
		return ": \"stats\" must be a list of numbers"
	for stat: String in settings["stats"]:
		if not Stats.has(StringName(stat)):
			return ": there is no stat called \"%s\"" % stat
		if not settings["stats"][stat] is float or settings["stats"][stat] < 0.0:
			return ": \"%s\" must be a number, at least 0" % stat
	if settings.has("lowers"):
		var issue: String = problem_with_changes(settings["lowers"], all)
		if issue != "":
			return ": \"lowers\"" + issue
		if settings["lowers"].has(id) or settings["lowers"].values().min() < 0.0:
			return ": \"lowers\" must take levels off other conditions"
	return ""


static func _load() -> void:
	var text: String = FileAccess.get_file_as_string(PATH)
	var issue: String = check_text(text)
	if issue != "":
		printerr("Conditions: ", issue)
		(Engine.get_main_loop() as SceneTree).quit(1)
		return
	var all: Dictionary = JSON.parse_string(text)
	for id: String in all:
		var settings: Dictionary = all[id]
		var found: ConditionKind = ConditionKind.new()
		found.id = StringName(id)
		found.title = settings["name"]
		found.about = settings["about"]
		found.seconds = settings["seconds"]
		found.most = int(settings["most"])
		found.look = StringName(settings["look"])
		found.source = StringName(settings.get("from", ""))
		for stat: String in settings["stats"]:
			found.stats[StringName(stat)] = settings["stats"][stat]
		var lowers: Dictionary = settings.get("lowers", {})
		for other: String in lowers:
			found.lowers[StringName(other)] = int(lowers[other])
		_kinds[found.id] = found
