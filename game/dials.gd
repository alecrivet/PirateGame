class_name Dials
extends RefCounted
## The numbers a host may change during play, from data/dials.json. Each is a Tuning key with limits.

const PATH: String = "res://data/dials.json"
const NUMBERS: Array[String] = ["least", "most", "step"]

static var _kinds: Dictionary[String, Dictionary] = {}


## In the order of the file, which is also the order on screen.
static func kinds() -> Dictionary[String, Dictionary]:
	if _kinds.is_empty():
		var text: String = FileAccess.get_file_as_string(PATH)
		var issue: String = check_text(text)
		if issue != "":
			printerr("Dials: ", issue)
			(Engine.get_main_loop() as SceneTree).quit(1)
			return _kinds
		var all: Dictionary = JSON.parse_string(text)
		for key: String in all:
			_kinds[key] = all[key]
	return _kinds


static func within(key: String, value: float) -> float:
	return clampf(value, kinds()[key]["least"], kinds()[key]["most"])


## Returns the first mistake, or "".
static func check_text(text: String) -> String:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return "dials.json is not valid JSON (line %d: %s)" % [json.get_error_line() + 1, json.get_error_message()]
	if not json.data is Dictionary:
		return "dials.json must hold a list of Tuning keys"
	for key: String in json.data:
		var issue: String = _problem(key, json.data[key])
		if issue != "":
			return "dials.json: \"%s\"%s" % [key, issue]
	return ""


## Continues a sentence that starts with the dial's key.
static func _problem(key: String, dial: Variant) -> String:
	if not dial is Dictionary:
		return " must be a list of settings"
	var settings: Dictionary = dial
	for wanted: String in NUMBERS:
		if not settings.get(wanted) is float:
			return ": \"%s\" must be a number" % wanted
	if not settings.get("name") is String or settings["name"] == "":
		return " must have a name"
	if settings.size() != NUMBERS.size() + 1:
		return " may only have a name, least, most and step"
	if settings["step"] <= 0.0 or settings["least"] >= settings["most"]:
		return ": \"step\" must be above 0, and \"least\" below \"most\""
	var issue: String = Tuning.problem(key)
	if issue != "":
		return ": " + issue
	if Tuning.usual(key) < settings["least"] or Tuning.usual(key) > settings["most"]:
		return ": its usual value must be between \"least\" and \"most\""
	return ""
