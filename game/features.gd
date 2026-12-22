class_name Features
extends RefCounted
## Which features are switched on, from data/features.json. Everyone in a game uses the host's.
## Ask when it matters, and don't keep the answer: joining a game can change it.

const PATH: String = "res://data/features.json"

var _on: Dictionary[StringName, bool] = {}
var _titles: Dictionary[StringName, String] = {}


## Choices switch some on, or off with a minus, such as "fishing,-conditions".
func _init(choices: String = usual_choices(Options.text("features"), Options.has("debug"))) -> void:
	var text: String = FileAccess.get_file_as_string(PATH)
	var issue: String = check_text(text)
	if issue != "":
		_stop(issue)
		return
	var all: Dictionary = JSON.parse_string(text)
	for id: String in all:
		_on[StringName(id)] = all[id]["on"]
		_titles[StringName(id)] = all[id]["name"]
	for choice: String in choices.split(",", false):
		override(StringName(choice.trim_prefix("-")), not choice.begins_with("-"))


## What this PC starts every game with. Debugging brings the table with one of everything.
static func usual_choices(asked: String, debugging: bool) -> String:
	return asked + ",debug_table" if debugging else asked


func on(id: StringName) -> bool:
	if not _on.has(id):
		_stop("there is no feature called \"%s\"" % id)
		return false
	return _on[id]


## All of them, in the order of the file.
func ids() -> Array[StringName]:
	return _on.keys()


func title(id: StringName) -> String:
	return _titles[id]


## The same as on(), for screens that go through ids(). Tests count on() as real use of a feature.
func on_now(id: StringName) -> bool:
	return _on[id]


## Switches one for this run only.
func override(id: StringName, now: bool) -> void:
	if not _on.has(id):
		_stop("there is no feature called \"%s\"" % id)
		return
	_on[id] = now


## For the host's answer to someone joining.
func to_data() -> Dictionary:
	var data: Dictionary = {}
	for id: StringName in _on:
		data[String(id)] = _on[id]
	return data


## Takes over the host's. Returns false, and changes nothing, if they don't have the same features.
func adopt(data: Variant) -> bool:
	if not data is Dictionary or data.size() != _on.size():
		return false
	for id: Variant in data:
		if not id is String or not _on.has(StringName(id)) or not data[id] is bool:
			return false
	for id: String in data:
		_on[StringName(id)] = data[id]
	return true


## Returns the first mistake, or "".
static func check_text(text: String) -> String:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return "features.json is not valid JSON (line %d: %s)" % [json.get_error_line() + 1, json.get_error_message()]
	if not json.data is Dictionary:
		return "features.json must hold a list of named features"
	for id: String in json.data:
		var issue: String = _problem(json.data[id])
		if issue != "":
			return "features.json: \"%s\"%s" % [id, issue]
	return ""


## Continues a sentence that starts with the feature's name.
static func _problem(feature: Variant) -> String:
	if not feature is Dictionary:
		return " must be a list of settings"
	var settings: Dictionary = feature
	if not settings.get("name") is String or settings["name"] == "":
		return " must have a name"
	if not settings.get("on") is bool:
		return ": \"on\" must be true or false"
	if settings.size() != 2:
		return " may only have a name and on"
	return ""


static func _stop(message: String) -> void:
	printerr("Features: ", message)
	(Engine.get_main_loop() as SceneTree).quit(1)
