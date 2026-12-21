class_name Settings
extends RefCounted
## What this player chose, remembered between runs. The choices are listed in data/settings.json,
## and each gets a slider on the settings screen by itself. Use one with Settings.number(&"volume").

const PATH: String = "res://data/settings.json"
const SAVED: String = "user://settings.json"
const TEXTS: Array[String] = ["name", "about"]
const NUMBERS: Array[String] = ["least", "most", "step", "start"]

static var _kinds: Dictionary[StringName, Dictionary] = {}
static var _chosen: Dictionary[StringName, float] = {}
static var _typed: Dictionary[StringName, String] = {}
static var _file: String = ""


## Reads choices from this file and saves them there. With "", nothing is read or saved,
## which is how tests, robots and screenshots stay out of the player's own file.
static func use_file(path: String) -> void:
	_file = path
	_chosen.clear()
	_typed.clear()
	if path == "" or not FileAccess.file_exists(path):
		return
	# This file is the player's, not ours. If it's damaged, start over instead of stopping.
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return
	var chosen: Variant = (json.data as Dictionary).get("chosen")
	if chosen is Dictionary:
		for id: String in chosen:
			if kinds().has(StringName(id)) and chosen[id] is float:
				_chosen[StringName(id)] = _within(StringName(id), chosen[id])
	var typed: Variant = (json.data as Dictionary).get("typed")
	if typed is Dictionary:
		for id: String in typed:
			if typed[id] is String:
				_typed[StringName(id)] = typed[id]


static func number(id: StringName) -> float:
	return _chosen.get(id, kinds()[id]["start"])


static func choose(id: StringName, value: float) -> void:
	_chosen[id] = _within(id, value)
	_save()


## Something typed or picked on a menu, such as the player's name.
static func recall(id: StringName, fallback: String = "") -> String:
	return _typed.get(id, fallback)


static func remember(id: StringName, text: String) -> void:
	_typed[id] = text
	_save()


## Every setting, in the order of the file, which is also the order on screen.
static func kinds() -> Dictionary[StringName, Dictionary]:
	if _kinds.is_empty():
		var text: String = FileAccess.get_file_as_string(PATH)
		var issue: String = check_text(text)
		if issue != "":
			printerr("Settings: ", issue)
			(Engine.get_main_loop() as SceneTree).quit(1)
			return _kinds
		var entries: Dictionary = JSON.parse_string(text)
		for id: String in entries:
			_kinds[StringName(id)] = entries[id]
	return _kinds


## Returns the first mistake, or "".
static func check_text(text: String) -> String:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return "settings.json is not valid JSON (line %d: %s)" % [json.get_error_line() + 1, json.get_error_message()]
	if not json.data is Dictionary:
		return "settings.json must hold a list of named settings"
	var entries: Dictionary = json.data
	for id: String in entries:
		var issue: String = _problem(entries[id])
		if issue != "":
			return "settings.json: \"%s\"%s" % [id, issue]
	return ""


## Continues a sentence that starts with the setting's name.
static func _problem(entry: Variant) -> String:
	if not entry is Dictionary:
		return " must be a list of values"
	var values: Dictionary = entry
	for key: String in values:
		if not (key in TEXTS or key in NUMBERS):
			return " has an unknown value called \"%s\"" % key
	for key: String in TEXTS + NUMBERS:
		if not values.has(key):
			return " has no \"%s\"" % key
		if key in TEXTS and not values[key] is String:
			return ": \"%s\" must be text" % key
		if key in NUMBERS and not values[key] is float:
			return ": \"%s\" must be a number" % key
	if values["step"] <= 0.0:
		return ": \"step\" must be more than 0"
	if values["start"] < values["least"] or values["start"] > values["most"]:
		return ": \"start\" must be between \"least\" and \"most\""
	return ""


static func _within(id: StringName, value: float) -> float:
	return clampf(value, kinds()[id]["least"], kinds()[id]["most"])


static func _save() -> void:
	if _file == "":
		return
	var file: FileAccess = FileAccess.open(_file, FileAccess.WRITE)
	if file == null:
		push_warning("Couldn't save settings: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify({"chosen": _chosen, "typed": _typed}, "\t"))
	file.close()
