class_name EffectCatalog
extends RefCounted
## Every visual effect, read from data/effects.json. The limits are those in docs/design/vfx-bible.md.

const PATH: String = "res://data/effects.json"
## A loop lasts as long as what it shows. A burst plays once.
const KINDS: Array[String] = ["loop", "burst"]
const KEYS: Array[String] = ["about", "kind", "count", "seconds", "size", "colors", "area", "height", "speed", "rise", "glows"]
const MOST_CUBES: int = 64
const LONGEST: float = 2.0
const SIZES: Array[float] = [0.0625, 0.125, 0.25]
const MOST_COLORS: int = 4
## Farther than this nobody can make out the cubes.
const VISIBLE_TO: float = 60.0
## Closer than this a single cube would fill the screen, as when a wall pushes the camera in.
const VISIBLE_FROM: float = 1.5

static var _effects: Dictionary[StringName, Dictionary] = {}


static func has(id: StringName) -> bool:
	return _all().has(id)


static func is_burst(id: StringName) -> bool:
	return has(id) and _all()[id]["kind"] == "burst"


## A new one, ready to add to whatever it belongs to. A burst removes itself when it's over.
static func create(id: StringName) -> CPUParticles3D:
	var settings: Dictionary = _all()[id]
	var made: CPUParticles3D = CPUParticles3D.new()
	made.name = String(id).to_pascal_case()
	made.amount = int(settings["count"])
	made.lifetime = settings["seconds"]
	# Stays with what it's on, so nothing streams off the stern of a moving ship.
	made.local_coords = true
	made.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	made.emission_box_extents = Vector3(settings["area"][0], settings["area"][1], settings["area"][2])
	made.position.y = settings["height"]
	made.direction = Vector3.UP
	made.spread = 50.0
	made.initial_velocity_min = settings["speed"] * 0.5
	made.initial_velocity_max = settings["speed"]
	made.gravity = Vector3(0.0, settings["rise"], 0.0)
	made.visibility_range_begin = VISIBLE_FROM
	made.visibility_range_end = VISIBLE_TO
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.mesh = _cube(settings["size"], settings["glows"])
	made.color_initial_ramp = _steps(settings["colors"])
	# Cubes shrink away. Fading would need see-through ones.
	var shrink: Curve = Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.6, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	made.scale_amount_curve = shrink
	if settings["kind"] == "burst":
		made.one_shot = true
		made.explosiveness = 0.95
		made.finished.connect(made.queue_free)
	return made


## Returns the first mistake, or "".
static func check_text(text: String) -> String:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return "effects.json is not valid JSON (line %d: %s)" % [json.get_error_line() + 1, json.get_error_message()]
	if not json.data is Dictionary:
		return "effects.json must hold a list of named effects"
	for id: String in json.data:
		var issue: String = _problem(json.data[id])
		if issue != "":
			return "effects.json: \"%s\"%s" % [id, issue]
	return ""


## Continues a sentence that starts with the effect's name.
static func _problem(effect: Variant) -> String:
	if not effect is Dictionary:
		return " must be a list of settings"
	var settings: Dictionary = effect
	for key: String in KEYS:
		if not settings.has(key):
			return " has no \"%s\"" % key
	for key: String in settings:
		if not key in KEYS:
			return " has an unknown setting called \"%s\"" % key
	if not settings["about"] is String or settings["about"] == "":
		return ": \"about\" must say what it tells the player"
	if not settings["kind"] in KINDS:
		return ": \"kind\" must be one of %s" % ", ".join(KINDS)
	if not settings["glows"] is bool:
		return ": \"glows\" must be true or false"
	for key: String in ["count", "seconds", "size", "height", "speed", "rise"]:
		if not settings[key] is float:
			return ": \"%s\" must be a number" % key
	if settings["count"] < 1.0 or settings["count"] > MOST_CUBES:
		return " must have 1 to %d cubes" % MOST_CUBES
	if settings["seconds"] <= 0.0 or settings["seconds"] > LONGEST:
		return ": cubes must last up to %d seconds" % int(LONGEST)
	if not settings["size"] in SIZES:
		return ": \"size\" must be 0.0625, 0.125 or 0.25"
	if not settings["area"] is Array or settings["area"].size() != 3 or not settings["area"].all(_is_number):
		return ": \"area\" must be three numbers"
	var colors: Variant = settings["colors"]
	if not colors is Array or colors.is_empty() or colors.size() > MOST_COLORS:
		return " must have 1 to %d colors" % MOST_COLORS
	for color: Variant in colors:
		if not color is String or not Color.html_is_valid(color):
			return ": %s isn't a color such as \"#ECB840\"" % str(color)
	return ""


static func _is_number(value: Variant) -> bool:
	return value is float


static func _cube(size: float, glows: bool) -> BoxMesh:
	var cube: BoxMesh = BoxMesh.new()
	cube.size = Vector3.ONE * size
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 1.0
	if glows:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cube.material = paint
	return cube


## Each cube gets exactly one of the colors, never a mix.
static func _steps(colors: Array) -> Gradient:
	var steps: Gradient = Gradient.new()
	steps.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var offsets: PackedFloat32Array = []
	var list: PackedColorArray = []
	for i: int in colors.size():
		offsets.append(float(i) / colors.size())
		list.append(Color(colors[i] as String))
	steps.offsets = offsets
	steps.colors = list
	return steps


static func _all() -> Dictionary[StringName, Dictionary]:
	if _effects.is_empty():
		var text: String = FileAccess.get_file_as_string(PATH)
		var issue: String = check_text(text)
		if issue != "":
			printerr("Effects: ", issue)
			(Engine.get_main_loop() as SceneTree).quit(1)
			return _effects
		var found: Dictionary = JSON.parse_string(text)
		for id: String in found:
			_effects[StringName(id)] = found[id]
	return _effects
