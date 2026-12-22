class_name ThingCatalog
extends RefCounted
## Every kind of thing, read from data/things.json and checked for mistakes.

const PATH: String = "res://data/things.json"
## Where substances can be: on the outside, in the stomach or the hull, and in the heart, for feelings.
## The body holds wounds.
const PLACES: Array[StringName] = [&"on", &"inside", &"body", &"heart"]

static var _kinds: Dictionary[StringName, ThingKind] = {}


static func kinds() -> Dictionary[StringName, ThingKind]:
	if _kinds.is_empty():
		_load()
	return _kinds


## Null if there is no such kind.
static func kind(id: StringName) -> ThingKind:
	return kinds().get(id)


## Returns the first mistake, or "".
static func check_text(text: String) -> String:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return "things.json is not valid JSON (line %d: %s)" % [json.get_error_line() + 1, json.get_error_message()]
	if not json.data is Dictionary:
		return "things.json must hold a list of kinds of things"
	for id: String in json.data:
		if not json.data[id] is Dictionary or json.data[id].is_empty():
			return "things.json: \"%s\" must list places and liters" % id
		for place: String in json.data[id]:
			if not StringName(place) in PLACES:
				return "things.json: \"%s\": there is no place called \"%s\"" % [id, place]
			if not json.data[id][place] is float or json.data[id][place] <= 0.0:
				return "things.json: \"%s\": \"%s\" must be a number of liters above 0" % [id, place]
	return ""


static func _load() -> void:
	var text: String = FileAccess.get_file_as_string(PATH)
	var issue: String = check_text(text)
	if issue != "":
		printerr("Things: ", issue)
		(Engine.get_main_loop() as SceneTree).quit(1)
		return
	var all: Dictionary = JSON.parse_string(text)
	for id: String in all:
		var found: ThingKind = ThingKind.new()
		found.id = StringName(id)
		for place: String in all[id]:
			found.room[StringName(place)] = all[id][place]
		_kinds[found.id] = found
