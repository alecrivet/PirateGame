class_name ItemCatalog
extends RefCounted
## Every kind of item in the game, read from data/items.json and checked for mistakes.

const PATH: String = "res://data/items.json"
const CATEGORIES: Array[String] = ["material", "tool", "weapon", "food", "drink"]
## What using an item of each category is called. The others can't be used yet.
const VERBS: Dictionary[String, String] = {"food": "Eat", "drink": "Drink"}
const TEXTS: Array[String] = ["name", "category", "model", "about"]
const COUNTS: Array[String] = ["stack", "start_in_hold", "start_in_pack"]
const REQUIRED: Array[String] = ["name", "category", "weight", "stack", "model", "about"]

static var _kinds: Dictionary[StringName, ItemKind] = {}


## In the order of the file, which is also the order for sorting.
static func kinds() -> Dictionary[StringName, ItemKind]:
	if _kinds.is_empty():
		_load()
	return _kinds


## Null if there is no such item.
static func kind(id: StringName) -> ItemKind:
	return kinds().get(id)


## Returns the first mistake, or "".
static func check_text(text: String) -> String:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return "items.json is not valid JSON (line %d: %s)" % [json.get_error_line() + 1, json.get_error_message()]
	if not json.data is Dictionary:
		return "items.json must hold a list of named items"
	var items: Dictionary = json.data
	for id: String in items:
		var issue: String = _problem(items[id])
		if issue != "":
			return "items.json: \"%s\"%s" % [id, issue]
	return ""


## Continues a sentence that starts with the item's name.
static func _problem(item: Variant) -> String:
	if not item is Dictionary:
		return " must be a list of settings"
	var settings: Dictionary = item
	for key: String in REQUIRED:
		if not settings.has(key):
			return " has no \"%s\"" % key
	for key: String in settings:
		var value: Variant = settings[key]
		if key in TEXTS:
			if not value is String:
				return ": \"%s\" must be text" % key
		elif key in COUNTS:
			if not value is float or value < 1.0 or value != floorf(value):
				return ": \"%s\" must be a whole number, at least 1" % key
		elif key == "weight":
			if not value is float:
				return ": \"weight\" must be a number"
			if value < 0.0:
				return ": \"weight\" can't be negative"
		elif key == "holds":
			var issue: String = SubstanceCatalog.problem_with_liters(value, &"inside")
			# What breaks spills, so it has to be able to be on things too.
			if issue == "" and settings.has("breaks"):
				issue = SubstanceCatalog.problem_with_liters(value, &"on")
			if issue != "":
				return ": \"holds\"" + issue
		elif key == "dig_seconds":
			if not value is float or value <= 0.0:
				return ": \"dig_seconds\" must be a number above 0"
		elif key == "ground":
			var issue: String = _problem_with_ground(value)
			if issue != "":
				return ": \"ground\"" + issue
		elif key == "breaks":
			if not value is String or not EffectCatalog.is_burst(StringName(value)):
				return ": \"breaks\" must name a burst in effects.json"
		else:
			return " has an unknown setting called \"%s\"" % key
	if not settings["category"] in CATEGORIES:
		return ": there is no category called \"%s\"" % settings["category"]
	if settings.has("holds") and not VERBS.has(settings["category"]):
		return ": something of category \"%s\" can't be used yet" % settings["category"]
	if not ResourceLoader.exists("res://assets/models/%s.glb" % settings["model"]):
		return ": there is no model called \"%s\"" % settings["model"]
	return ""


static func _problem_with_ground(ground: Variant) -> String:
	if not ground is Dictionary or ground.size() != 3 or not ground.has_all(["surfaces", "look", "sound"]):
		return " must be \"surfaces\", a \"look\" and a \"sound\""
	if not ground["surfaces"] is Array or ground["surfaces"].is_empty():
		return ": \"surfaces\" must be a list of at least one"
	for key: String in ["look", "sound"]:
		if not ground[key] is String:
			return ": \"%s\" must be text" % key
	for surface: Variant in ground["surfaces"]:
		if not surface is String or not IslandGenerator.Surface.has((surface as String).to_upper()):
			return ": there is no surface called \"%s\"" % str(surface)
	if not EffectCatalog.is_burst(StringName(ground["look"])):
		return ": there is no burst called \"%s\" in effects.json" % ground["look"]
	if not ResourceLoader.exists("res://assets/sounds/%s.wav" % ground["sound"]):
		return ": there is no sound called \"%s\"" % ground["sound"]
	return ""


static func _load() -> void:
	var text: String = FileAccess.get_file_as_string(PATH)
	var issue: String = check_text(text)
	if issue != "":
		printerr("Items: ", issue)
		(Engine.get_main_loop() as SceneTree).quit(1)
		return
	var items: Dictionary = JSON.parse_string(text)
	for id: String in items:
		var settings: Dictionary = items[id]
		var found: ItemKind = ItemKind.new()
		found.id = StringName(id)
		found.title = settings["name"]
		found.category = StringName(settings["category"])
		found.weight = settings["weight"]
		found.stack = int(settings["stack"])
		found.model = StringName(settings["model"])
		found.about = settings["about"]
		found.start_in_hold = int(settings.get("start_in_hold", 0))
		found.start_in_pack = int(settings.get("start_in_pack", 0))
		found.breaks = StringName(settings.get("breaks", ""))
		var holds: Dictionary = settings.get("holds", {})
		for substance: String in holds:
			found.holds[StringName(substance)] = holds[substance]
		found.dig_seconds = settings.get("dig_seconds", 0.0)
		if settings.has("ground"):
			for surface: String in settings["ground"]["surfaces"]:
				found.grounds.append(IslandGenerator.Surface[surface.to_upper()])
			found.ground_look = StringName(settings["ground"]["look"])
			found.ground_sound = StringName(settings["ground"]["sound"])
		_kinds[found.id] = found
