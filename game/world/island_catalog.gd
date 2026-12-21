class_name IslandCatalog
extends RefCounted
## Every kind of island, read from data/islands.json and checked for mistakes.
## To add one, add an entry. No code names a particular kind.

const PATH: String = "res://data/islands.json"
## Every number of a kind, with the lowest and highest it can be.
const NUMBERS: Dictionary[String, Vector2] = {
	"bearing": Vector2(0, 360), "spread": Vector2(1, 180), "from": Vector2(0, 100000), "to": Vector2(0, 100000),
	"share": Vector2(0.001, 1000), "smallest": Vector2(20, 250), "largest": Vector2(20, 250), "promised": Vector2(0, 250),
	"peak": Vector2(0, 3), "climb": Vector2(0.05, 1), "beach": Vector2(1, 60), "bays": Vector2(0, 0.7),
	"inlets": Vector2(0, 1), "ridges": Vector2(0, 1), "lopsided": Vector2(0, 1), "terraces": Vector2(0, 20),
	"spiral": Vector2(0, 1), "lagoon": Vector2(0, 0.8), "gate": Vector2(0, 100), "bumps": Vector2(0, 5),
	"high": Vector2(0, 1),
}
## What the ground is called in the file, in the order of IslandGenerator.Surface.
const GROUNDS: Array[String] = ["beach", "low", "cliff", "high"]
const SIZE_NUMBERS: Dictionary[String, Vector2] = {
	"share": Vector2(0, 1), "smallest": Vector2(20, 250), "largest": Vector2(20, 250),
}

## In the order of the file.
var kinds: Dictionary[StringName, IslandKind] = {}
## The kind of the island everyone starts on, in the middle of the world.
var first: IslandKind
## Colors of the open seabed: top and below.
var seabed: Array[Color] = []
## How big islands are: x is the share of islands, y and z the smallest and largest radius.
var sizes: Array[Vector3] = []

static var _loaded: IslandCatalog = null
## Several threads may ask first.
static var _lock: Mutex = Mutex.new()


## The game's own.
static func main() -> IslandCatalog:
	_lock.lock()
	if _loaded == null:
		var text: String = FileAccess.get_file_as_string(PATH)
		var issue: String = check_text(text)
		if issue != "":
			printerr("Islands: ", issue)
			(Engine.get_main_loop() as SceneTree).quit(1)
		else:
			_loaded = parse(text)
	_lock.unlock()
	return _loaded


## The kinds that can grow at a place, measured from the middle of the world.
func growing_at(place: Vector2) -> Array[IslandKind]:
	return kinds.values().filter(func(kind: IslandKind) -> bool: return kind.grows_at(place))


## Returns the first mistake, or "".
static func check_text(text: String) -> String:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return "islands.json is not valid JSON (line %d: %s)" % [json.get_error_line() + 1, json.get_error_message()]
	var issue: String = _problem(json.data)
	if issue == "":
		issue = parse(text)._gap_problem()
	return "" if issue == "" else "islands.json" + issue


## The text must have passed check_text.
static func parse(text: String) -> IslandCatalog:
	var data: Dictionary = JSON.parse_string(text)
	var made: IslandCatalog = IslandCatalog.new()
	for color: String in data["seabed"]:
		made.seabed.append(Color.html(color))
	for size: Dictionary in data["sizes"]:
		made.sizes.append(Vector3(size["share"], size["smallest"], size["largest"]))
	for id: String in data["kinds"]:
		made.kinds[StringName(id)] = _kind(StringName(id), data["kinds"][id])
	made.first = made.kinds[StringName(data["first"])]
	return made


## Every place in the world needs at least one kind that can grow there.
func _gap_problem() -> String:
	for away: int in range(0, int(Tuning.number("world.radius")) + 1, 100):
		for bearing: int in range(0, 360, 5):
			if growing_at(Vector2.UP.rotated(deg_to_rad(bearing)) * away).is_empty():
				return ": nothing grows %d m from the middle of the world, at %d degrees" % [away, bearing]
	return ""


static func _kind(id: StringName, entry: Dictionary) -> IslandKind:
	var kind: IslandKind = IslandKind.new()
	kind.id = id
	for key: String in NUMBERS:
		kind.set(key, entry[key])
	for ground: String in GROUNDS:
		kind.tops.append(Color.html(entry["colors"][ground][0]))
		kind.below.append(Color.html(entry["colors"][ground][1]))
	for rule: Dictionary in entry["props"]:
		var prop: IslandProp = IslandProp.new()
		prop.model = StringName(rule["model"])
		prop.on = GROUNDS.find(rule["on"])
		prop.chance = rule["chance"]
		prop.above = rule["above"]
		prop.level = rule["level"]
		kind.props.append(prop)
	kind.first_names = PackedStringArray(entry["names"]["first"])
	kind.last_names = PackedStringArray(entry["names"]["last"])
	return kind


## These continue a sentence that starts with the name of the entry.
static func _problem(data: Variant) -> String:
	var issue: String = _keys_problem(data, ["first", "seabed", "sizes", "kinds"])
	if issue != "":
		return issue
	if not _are_colors(data["seabed"]):
		return ": \"seabed\" must be two colors"
	if not data["sizes"] is Array or (data["sizes"] as Array).is_empty():
		return ": \"sizes\" must be a list"
	var total: float = 0.0
	for size: Variant in data["sizes"]:
		issue = _numbers_problem(size, SIZE_NUMBERS, [])
		if issue != "":
			return ": a size" + issue
		total += size["share"]
	if absf(total - 1.0) > 0.001:
		return ": the shares of all sizes must add up to 1, not %s" % total
	if not data["kinds"] is Dictionary:
		return ": \"kinds\" must be a list of named kinds"
	for id: String in data["kinds"]:
		issue = _kind_problem(data["kinds"][id])
		if issue != "":
			return ": \"%s\"%s" % [id, issue]
	if not data["first"] is String or not (data["kinds"] as Dictionary).has(data["first"]):
		return ": \"first\" must be one of the kinds"
	return ""


static func _kind_problem(entry: Variant) -> String:
	var issue: String = _numbers_problem(entry, NUMBERS, ["colors", "props", "names"])
	if issue != "":
		return issue
	for pair: Array in [["smallest", "largest"], ["from", "to"], ["promised", "largest"]]:
		if entry[pair[0]] > entry[pair[1]]:
			return ": \"%s\" can't be more than \"%s\"" % pair
	issue = _keys_problem(entry["colors"], GROUNDS)
	if issue != "":
		return ": \"colors\"" + issue
	for ground: String in GROUNDS:
		if not _are_colors(entry["colors"][ground]):
			return ": \"%s\" must be two colors" % ground
	if not entry["props"] is Array:
		return ": \"props\" must be a list"
	var total: float = 0.0
	for rule: Variant in entry["props"]:
		issue = _prop_problem(rule)
		if issue != "":
			return ": a prop" + issue
	for ground: String in GROUNDS:
		total = 0.0
		for rule: Dictionary in entry["props"]:
			total += rule["chance"] if rule["on"] == ground else 0.0
		if total > 1.0:
			return ": the chances of its props on \"%s\" add up to more than 1" % ground
	issue = _keys_problem(entry["names"], ["first", "last"])
	if issue != "":
		return ": \"names\"" + issue
	for part: String in ["first", "last"]:
		var words: Variant = entry["names"][part]
		if not words is Array or (words as Array).is_empty() or not words.all(func(word: Variant) -> bool: return word is String):
			return ": \"%s\" names must be a list of words" % part
	return ""


static func _prop_problem(rule: Variant) -> String:
	var issue: String = _numbers_problem(rule, {"chance": Vector2(0, 1), "above": Vector2(1, 200)}, ["model", "on", "level"])
	if issue != "":
		return issue
	if not rule["level"] is bool:
		return ": \"level\" must be true or false"
	if not rule["on"] in GROUNDS:
		return ": there is no ground called \"%s\"" % rule["on"]
	if not ResourceLoader.exists("res://assets/models/%s.glb" % rule["model"]):
		return ": there is no model called \"%s\"" % rule["model"]
	return ""


static func _are_colors(value: Variant) -> bool:
	return value is Array and value.size() == 2 and value.all(func(color: Variant) -> bool:
		return color is String and Color.html_is_valid(color))


static func _keys_problem(entry: Variant, keys: Array) -> String:
	if not entry is Dictionary:
		return " must be a list of settings"
	for key: String in keys:
		if not entry.has(key):
			return " has no \"%s\"" % key
	for key: String in entry:
		if not key in keys:
			return " has an unknown setting called \"%s\"" % key
	return ""


static func _numbers_problem(entry: Variant, numbers: Dictionary, others: Array) -> String:
	var issue: String = _keys_problem(entry, numbers.keys() + others)
	if issue != "":
		return issue
	for key: String in numbers:
		var limits: Vector2 = numbers[key]
		if not entry[key] is float or entry[key] < limits.x or entry[key] > limits.y:
			return ": \"%s\" must be a number from %s to %s" % [key, limits.x, limits.y]
	return ""
