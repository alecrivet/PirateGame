class_name PropCatalog
extends RefCounted
## Every kind of thing that stands in the world, read from data/props.json and checked for mistakes.
## To add one, add an entry and a model of a single part. No code names a particular prop.
##   "model"  assets/models/<model>.glb
##   "wide"   true if it is wider than a block, so digging beside it lowers it too
##   "solid"  the pieces you bump into. "at" is the middle of a piece's bottom; "size" is width, height, depth

const PATH: String = "res://data/props.json"
const LABEL: String = "Props"
const SETTINGS: Array[String] = ["model", "wide", "solid"]
const PART_SETTINGS: Array[String] = ["shape", "size", "at"]
const SHAPES: Array[String] = ["box", "cylinder"]

static var _kinds: Dictionary[StringName, PropKind] = {}


## Call once on the main thread before any other thread asks.
static func kinds() -> Dictionary[StringName, PropKind]:
	if _kinds.is_empty():
		var text: String = CatalogFile.read(PATH, LABEL, check_text)
		if text == "":
			return {}
		_kinds = parse(text)
	return _kinds


## Stops the game if there is no such prop.
static func kind(id: StringName) -> PropKind:
	if not kinds().has(id):
		# Other threads may ask too.
		CatalogFile.stop.call_deferred(LABEL, "props.json has no prop called \"%s\"" % id)
		return null
	return kinds()[id]


## Returns the first mistake, or "".
static func check_text(text: String) -> String:
	return CatalogFile.problem(PATH, "named props", text,
			func(_id: String, prop: Variant) -> String: return _problem(prop))


## The text must have passed check_text.
static func parse(text: String) -> Dictionary[StringName, PropKind]:
	var found: Dictionary[StringName, PropKind] = {}
	var props: Dictionary = JSON.parse_string(text)
	for id: String in props:
		var settings: Dictionary = props[id]
		var made: PropKind = PropKind.new()
		made.id = StringName(id)
		made.mesh = VoxelModels.mesh(settings["model"])
		made.wide = settings["wide"]
		for piece: Dictionary in settings["solid"]:
			made.solid.append(_part(piece))
		found[made.id] = made
	return found


static func _part(piece: Dictionary) -> PropKind.Part:
	var size: Vector3 = _vector(piece["size"])
	var part: PropKind.Part = PropKind.Part.new()
	part.size = size
	part.middle = _vector(piece["at"]) + Vector3.UP * size.y / 2.0
	if piece["shape"] == "box":
		var box: BoxShape3D = BoxShape3D.new()
		box.size = size
		part.shape = box
	else:
		var cylinder: CylinderShape3D = CylinderShape3D.new()
		cylinder.radius = size.x / 2.0
		cylinder.height = size.y
		part.shape = cylinder
	return part


static func _vector(numbers: Array) -> Vector3:
	return Vector3(numbers[0], numbers[1], numbers[2])


## These continue a sentence that starts with the prop's name.
static func _problem(prop: Variant) -> String:
	var issue: String = _names_problem(prop, SETTINGS)
	if issue != "":
		return issue
	var settings: Dictionary = prop
	if not settings["model"] is String:
		return ": \"model\" must be text"
	if not ResourceLoader.exists("res://assets/models/%s.glb" % settings["model"]):
		return ": there is no model called \"%s\"" % settings["model"]
	if VoxelModels.mesh(settings["model"]) == null:
		return ": the model \"%s\" must have a single part" % settings["model"]
	if not settings["wide"] is bool:
		return ": \"wide\" must be true or false"
	if not settings["solid"] is Array:
		return ": \"solid\" must be a list of pieces"
	for piece: Variant in settings["solid"]:
		issue = _part_problem(piece)
		if issue != "":
			return ": a solid piece%s" % issue
	return ""


static func _part_problem(piece: Variant) -> String:
	var issue: String = _names_problem(piece, PART_SETTINGS)
	if issue != "":
		return issue
	var settings: Dictionary = piece
	if not settings["shape"] in SHAPES:
		return " can't have the shape %s" % JSON.stringify(settings["shape"])
	for key: String in ["size", "at"]:
		var numbers: Variant = settings[key]
		if not numbers is Array or (numbers as Array).size() != 3 or not (numbers as Array).all(func(n: Variant) -> bool: return n is float):
			return ": \"%s\" must be three numbers" % key
	if (settings["size"] as Array).min() <= 0.0:
		return ": \"size\" must be more than zero"
	if settings["shape"] == "cylinder" and settings["size"][0] != settings["size"][2]:
		return ": a cylinder must be as deep as it is wide"
	return ""


## Exactly these settings, no more and no fewer.
static func _names_problem(entry: Variant, names: Array[String]) -> String:
	if not entry is Dictionary:
		return " must be a list of settings"
	var settings: Dictionary = entry
	for key: String in names:
		if not settings.has(key):
			return " has no \"%s\"" % key
	for key: String in settings:
		if not key in names:
			return " has an unknown setting called \"%s\"" % key
	return ""
