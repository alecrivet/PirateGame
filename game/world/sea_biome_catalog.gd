class_name SeaBiomeCatalog
extends RefCounted
## Every sea biome in the game, read from data/sea_biomes.json and checked for mistakes.
## To add one, add an entry. No code names a particular biome.
## Also the plain sea between them, from data/plain_sea.json.

const PATH: String = "res://data/sea_biomes.json"
const PLAIN_PATH: String = "res://data/plain_sea.json"
const COLORS: int = 5
## Every number of a biome or rule, with the lowest and highest it can be.
const BIOME_NUMBERS: Dictionary[String, Vector2] = {
	"patch_size": Vector2(50.0, 5000.0), "share": Vector2(0.0, 1.0), "clear_of_dock": Vector2(0.0, 5000.0),
	"ship_pace": Vector2(0.05, 2.0), "swim_pace": Vector2(0.05, 2.0),
}
## The same for the water, in a biome or not.
const WATER_NUMBERS: Dictionary[String, Vector2] = {"sight": Vector2(1.0, 200.0), "light_depth": Vector2(1.0, 1000.0)}
const WATER_LISTS: Array[String] = ["colors", "drift"]
const RULE_NUMBERS: Dictionary[String, Vector2] = {
	"spacing": Vector2(1.0, 1000.0), "chance": Vector2(0.0, 1.0), "depth": Vector2(0.0, 100.0), "room": Vector2(0.0, 100.0),
}
const LISTS: Array[String] = ["props", "creatures"]

static var _biomes: Dictionary[StringName, SeaBiome] = {}
static var _plain: SeaWater = null


static func biomes() -> Dictionary[StringName, SeaBiome]:
	if _biomes.is_empty():
		var text: String = FileAccess.get_file_as_string(PATH)
		var issue: String = check_text(text)
		if issue != "":
			printerr("Sea biomes: ", issue)
			(Engine.get_main_loop() as SceneTree).quit(1)
			return {}
		_biomes = parse(text)
	return _biomes


## The sea where there is no biome.
static func plain() -> SeaWater:
	if _plain == null:
		var text: String = FileAccess.get_file_as_string(PLAIN_PATH)
		var issue: String = check_plain_text(text)
		if issue != "":
			printerr("Plain sea: ", issue)
			(Engine.get_main_loop() as SceneTree).quit(1)
			return SeaWater.new()
		_plain = SeaWater.new()
		_fill_water(_plain, JSON.parse_string(text))
	return _plain


## Returns the first mistake, or "".
static func check_plain_text(text: String) -> String:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return "plain_sea.json is not valid JSON (line %d: %s)" % [json.get_error_line() + 1, json.get_error_message()]
	var issue: String = _numbers_problem(json.data, WATER_NUMBERS, WATER_LISTS)
	if issue == "":
		issue = _water_problem(json.data)
	return "plain_sea.json" + issue if issue != "" else ""


## Returns the first mistake, or "".
static func check_text(text: String) -> String:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return "sea_biomes.json is not valid JSON (line %d: %s)" % [json.get_error_line() + 1, json.get_error_message()]
	if not json.data is Dictionary:
		return "sea_biomes.json must hold a list of named biomes"
	var found: Dictionary = json.data
	for id: String in found:
		var issue: String = _biome_problem(found[id])
		if issue != "":
			return "sea_biomes.json: \"%s\"%s" % [id, issue]
	return ""


## The text must have passed check_text.
static func parse(text: String) -> Dictionary[StringName, SeaBiome]:
	var found: Dictionary[StringName, SeaBiome] = {}
	var entries: Dictionary = JSON.parse_string(text)
	for id: String in entries:
		var settings: Dictionary = entries[id]
		var biome: SeaBiome = SeaBiome.new()
		biome.id = StringName(id)
		biome.title = settings["name"]
		for key: String in BIOME_NUMBERS:
			biome.set(key, settings[key])
		_fill_water(biome, settings)
		biome.props = _rules(biome.id, settings["props"])
		biome.creatures = _rules(biome.id, settings["creatures"])
		found[biome.id] = biome
	return found


static func _fill_water(water: SeaWater, settings: Dictionary) -> void:
	for key: String in WATER_NUMBERS:
		water.set(key, settings[key])
	for color: String in settings["colors"]:
		water.colors.append(Color.html(color))
	for effect: String in settings["drift"]:
		water.drift.append(StringName(effect))


static func _rules(biome: StringName, entries: Dictionary) -> Array[SeaRule]:
	var found: Array[SeaRule] = []
	for kind: String in entries:
		var rule: SeaRule = SeaRule.new()
		rule.biome = biome
		rule.kind = StringName(kind)
		rule.title = entries[kind]["name"]
		for key: String in RULE_NUMBERS:
			rule.set(key, entries[kind][key])
		found.append(rule)
	return found


## These continue a sentence that starts with the name of the entry.
static func _biome_problem(entry: Variant) -> String:
	var numbers: Dictionary[String, Vector2] = BIOME_NUMBERS.duplicate()
	numbers.merge(WATER_NUMBERS)
	var issue: String = _numbers_problem(entry, numbers, ["name"] + WATER_LISTS + LISTS)
	if issue != "":
		return issue
	var settings: Dictionary = entry
	if not settings["name"] is String:
		return ": \"name\" must be text"
	issue = _water_problem(settings)
	if issue != "":
		return issue
	for list: String in LISTS:
		if not settings[list] is Dictionary:
			return ": \"%s\" must be a list of named rules" % list
		for kind: String in settings[list]:
			issue = _numbers_problem(settings[list][kind], RULE_NUMBERS, ["name"])
			if issue == "" and (not settings[list][kind]["name"] is String or settings[list][kind]["name"] == ""):
				issue = ": \"name\" must be text"
			if issue != "":
				return ": \"%s\"%s" % [kind, issue]
	return ""


static func _water_problem(settings: Dictionary) -> String:
	if not settings["colors"] is Array or (settings["colors"] as Array).size() != COLORS:
		return ": \"colors\" must be a list of %d colors" % COLORS
	for color: Variant in settings["colors"]:
		if not color is String or not Color.html_is_valid(color):
			return ": %s is not a color" % JSON.stringify(color)
	if not settings["drift"] is Array or (settings["drift"] as Array).is_empty():
		return ": \"drift\" must be a list of effects"
	for effect: Variant in settings["drift"]:
		if not effect is String or not EffectCatalog.has(StringName(effect)):
			return ": there is no effect called %s" % JSON.stringify(effect)
	return ""


static func _numbers_problem(entry: Variant, numbers: Dictionary[String, Vector2], others: Array) -> String:
	if not entry is Dictionary:
		return " must be a list of settings"
	var settings: Dictionary = entry
	for key: String in numbers.keys() + others:
		if not settings.has(key):
			return " has no \"%s\"" % key
	for key: String in settings:
		if key in others:
			continue
		if not numbers.has(key):
			return " has an unknown setting called \"%s\"" % key
		if not settings[key] is float or settings[key] < numbers[key].x or settings[key] > numbers[key].y:
			return ": \"%s\" must be a number from %s to %s" % [key, numbers[key].x, numbers[key].y]
	return ""
