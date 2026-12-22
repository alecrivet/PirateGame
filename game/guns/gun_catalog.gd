class_name GunCatalog
extends RefCounted
## Every item that shoots, read from data/guns.json and checked for mistakes.

const PATH: String = "res://data/guns.json"
## All are required. The first group must be above zero.
const ABOVE_ZERO: Array[String] = ["pellets", "size", "speed", "range", "reload"]
const NUMBERS: Array[String] = ["spread", "drop", "fuse", "bounce", "blast", "push", "kick"]

static var _kinds: Dictionary[StringName, GunKind] = {}


static func kinds() -> Dictionary[StringName, GunKind]:
	if _kinds.is_empty():
		_load()
	return _kinds


## Null if this item doesn't shoot.
static func kind(id: StringName) -> GunKind:
	return kinds().get(id)


## Returns the first mistake, or "".
static func check_text(text: String) -> String:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return "guns.json is not valid JSON (line %d: %s)" % [json.get_error_line() + 1, json.get_error_message()]
	if not json.data is Dictionary:
		return "guns.json must hold a list of named guns"
	var guns: Dictionary = json.data
	for id: String in guns:
		var issue: String = _problem(id, guns[id])
		if issue != "":
			return "guns.json: \"%s\"%s" % [id, issue]
	return ""


## Continues a sentence that starts with the gun's name.
static func _problem(id: String, gun: Variant) -> String:
	if ItemCatalog.kind(id) == null:
		return " is not an item in items.json"
	if not gun is Dictionary:
		return " must be a list of settings"
	var settings: Dictionary = gun
	for key: String in ABOVE_ZERO + NUMBERS:
		if not settings.has(key):
			return " has no \"%s\"" % key
		if not settings[key] is float or settings[key] < 0.0:
			return ": \"%s\" must be a number, and not negative" % key
		if key in ABOVE_ZERO and settings[key] == 0.0:
			return ": \"%s\" must be more than 0" % key
	for key: String in settings:
		if not key in ABOVE_ZERO and not key in NUMBERS and key != "sound" and key != "hit":
			return " has an unknown setting called \"%s\"" % key
	if not settings.get("hit") is Dictionary:
		return " needs a \"hit\": liters by place, or {} to harm nobody"
	for place: String in settings["hit"]:
		var issue: String = SubstanceCatalog.problem_with_liters(settings["hit"][place], StringName(place))
		if issue != "":
			return ": \"hit\"" + issue
	if settings["pellets"] != floorf(settings["pellets"]):
		return ": \"pellets\" must be a whole number"
	if settings["bounce"] >= 1.0:
		return ": \"bounce\" must be less than 1, or it never comes to rest"
	if settings["bounce"] > 0.0 and settings["fuse"] == 0.0:
		return " bounces, so it needs a \"fuse\""
	if not settings.get("sound") is String or not ResourceLoader.exists("res://assets/sounds/%s.wav" % settings["sound"]):
		return " needs a \"sound\" from assets/sounds"
	return ""


static func _load() -> void:
	var text: String = FileAccess.get_file_as_string(PATH)
	var issue: String = check_text(text)
	if issue != "":
		printerr("Guns: ", issue)
		(Engine.get_main_loop() as SceneTree).quit(1)
		return
	var guns: Dictionary = JSON.parse_string(text)
	for id: String in guns:
		var found: GunKind = GunKind.new()
		found.id = StringName(id)
		for key: String in guns[id]:
			found.set(key, guns[id][key])
		_kinds[found.id] = found
