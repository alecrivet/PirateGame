class_name ConditionCatalog
extends RefCounted
## Every condition in the game, read from data/conditions.json and checked for mistakes.

const PATH: String = "res://data/conditions.json"
const REQUIRED: Array[String] = ["name", "about", "most", "look", "stats"]
const GIVES_OFF: Array[String] = ["substance", "to", "liters", "reach"]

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
		var issue: String = _problem(found[id])
		if issue != "":
			return "conditions.json: \"%s\"%s" % [id, issue]
	return ""


## Continues a sentence that starts with the condition's name.
static func _problem(condition: Variant) -> String:
	if not condition is Dictionary:
		return " must be a list of settings"
	var settings: Dictionary = condition
	for key: String in REQUIRED:
		if not settings.has(key):
			return " has no \"%s\"" % key
	for key: String in settings:
		if not key in REQUIRED and key != "gives_off" and key != "from":
			return " has an unknown setting called \"%s\"" % key
	for key: String in ["name", "about"]:
		if not settings[key] is String:
			return ": \"%s\" must be text" % key
	if not settings["most"] is float or settings["most"] < 1.0 or settings["most"] != floorf(settings["most"]):
		return ": \"most\" must be a whole number, at least 1"
	if settings.has("from") and (not settings["from"] is float or settings["from"] < 0.0):
		return ": \"from\" must be a number, at least 0"
	if not settings["look"] is String or not EffectCatalog.has(StringName(settings["look"])):
		return ": there is no effect called \"%s\"" % settings["look"]
	if not settings["stats"] is Dictionary:
		return ": \"stats\" must be a list of numbers"
	for stat: String in settings["stats"]:
		if not Stats.has(StringName(stat)):
			return ": there is no stat called \"%s\"" % stat
		if not settings["stats"][stat] is float or settings["stats"][stat] < 0.0:
			return ": \"%s\" must be a number, at least 0" % stat
	return _problem_with_gives_off(settings["gives_off"]) if settings.has("gives_off") else ""


## SubstanceCatalog checks that the substances exist, because substances are read after conditions.
static func _problem_with_gives_off(list: Variant) -> String:
	const SHAPE: String = ": \"gives_off\" must be a list, each with a substance, to, liters and reach"
	if not list is Array or (list as Array).is_empty():
		return SHAPE
	for gives: Variant in list:
		if not gives is Dictionary or gives.size() != GIVES_OFF.size() or not (gives as Dictionary).has_all(GIVES_OFF):
			return SHAPE
		var issue: String = _problem_with_one(gives)
		if issue != "":
			return issue
	return ""


static func _problem_with_one(gives: Dictionary) -> String:
	for key: String in ["substance", "to"]:
		if not gives[key] is String or gives[key] == "":
			return ": \"%s\" must be text" % key
	for key: String in ["liters", "reach"]:
		if not gives[key] is float or gives[key] <= 0.0:
			return ": \"%s\" must be a number above 0" % key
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
		found.most = int(settings["most"])
		found.from = settings.get("from", 0.0)
		found.look = StringName(settings["look"])
		for stat: String in settings["stats"]:
			found.stats[StringName(stat)] = settings["stats"][stat]
		for entry: Dictionary in settings.get("gives_off", []):
			var gives: ConditionKind.GivesOff = ConditionKind.GivesOff.new()
			gives.substance = StringName(entry["substance"])
			gives.to = StringName(entry["to"])
			gives.liters = entry["liters"]
			gives.reach = entry["reach"]
			found.gives_off.append(gives)
		_kinds[found.id] = found
