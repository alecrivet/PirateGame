class_name CreatureCatalog
extends RefCounted
## Every kind of creature in the game, read from data/creatures.json and checked for mistakes.
## To add one, make a model, add an entry, and say where it lives in data/sea_biomes.json. No code names a particular kind.

const PATH: String = "res://data/creatures.json"
## Every number of a kind, with the lowest and highest it can be.
const NUMBERS: Dictionary[String, Vector2] = {
	"size": Vector2(0.2, 20.0), "draft": Vector2(0.0, 20.0), "notice": Vector2(1.0, 60.0),
	"wind_up": Vector2(0.5, 10.0), "leap_height": Vector2(0.5, 30.0), "leap_length": Vector2(1.0, 100.0),
	"leap_time": Vector2(0.2, 10.0), "rest": Vector2(0.0, 600.0), "shove": Vector2(0.0, 50.0),
}

static var _kinds: Dictionary[StringName, CreatureKind] = {}


static func kinds() -> Dictionary[StringName, CreatureKind]:
	if _kinds.is_empty():
		var text: String = FileAccess.get_file_as_string(PATH)
		var issue: String = check_text(text)
		if issue != "":
			stop(issue)
			return {}
		_kinds = parse(text)
	return _kinds


## Returns the first mistake, or "".
static func check_text(text: String) -> String:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return "creatures.json is not valid JSON (line %d: %s)" % [json.get_error_line() + 1, json.get_error_message()]
	if not json.data is Dictionary:
		return "creatures.json must hold a list of named creatures"
	var found: Dictionary = json.data
	for id: String in found:
		var issue: String = _problem(found[id])
		if issue != "":
			return "creatures.json: \"%s\"%s" % [id, issue]
	return ""


## Returns the first creature of a biome that is not one of these kinds, as a sentence, or "".
static func check_homes(biome: SeaBiome, known: Dictionary[StringName, CreatureKind]) -> String:
	for rule: SeaRule in biome.creatures:
		if not known.has(rule.kind):
			return "sea_biomes.json: \"%s\" has a creature called \"%s\", which is not in creatures.json" % [biome.id, rule.kind]
	return ""


## The text must have passed check_text.
static func parse(text: String) -> Dictionary[StringName, CreatureKind]:
	var found: Dictionary[StringName, CreatureKind] = {}
	var entries: Dictionary = JSON.parse_string(text)
	for id: String in entries:
		var kind: CreatureKind = CreatureKind.new()
		kind.id = StringName(id)
		kind.model = StringName(entries[id]["model"])
		kind.splash = StringName(entries[id]["splash"])
		for substance: String in entries[id]["leaves"]:
			kind.leaves[StringName(substance)] = entries[id]["leaves"][substance]
		for key: String in NUMBERS:
			kind.set(key, entries[id][key])
		found[kind.id] = kind
	return found


## Ends the game with a message.
static func stop(issue: String) -> void:
	printerr("Creatures: ", issue)
	(Engine.get_main_loop() as SceneTree).quit(1)


## Continues a sentence that starts with the creature's name.
static func _problem(entry: Variant) -> String:
	if not entry is Dictionary:
		return " must be a list of settings"
	var settings: Dictionary = entry
	for key: String in ["model", "splash", "leaves"] + NUMBERS.keys():
		if not settings.has(key):
			return " has no \"%s\"" % key
	for key: String in settings:
		if key == "model":
			if not settings[key] is String:
				return ": \"model\" must be text"
			if not ResourceLoader.exists("res://assets/models/%s.glb" % settings[key]):
				return ": there is no model called \"%s\"" % settings[key]
		elif key == "splash":
			if not settings[key] is String or not EffectCatalog.has(StringName(settings[key])):
				return ": there is no effect called %s" % JSON.stringify(settings[key])
		elif key == "leaves":
			var issue: String = SubstanceCatalog.problem_with_liters(settings[key], &"on")
			if issue != "":
				return ": \"leaves\"%s" % issue
		elif not NUMBERS.has(key):
			return " has an unknown setting called \"%s\"" % key
		elif not settings[key] is float or settings[key] < NUMBERS[key].x or settings[key] > NUMBERS[key].y:
			return ": \"%s\" must be a number from %s to %s" % [key, NUMBERS[key].x, NUMBERS[key].y]
	return ""
