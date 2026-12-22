class_name Protocol
extends RefCounted
## Two games can play together when their protocols match, whatever builds they are. The protocol is a
## fingerprint of what both must share, worked out from the game itself, so nobody numbers it by hand:
## the calls between PCs, the packed state, the names of the content, what the world and ships are made
## from, and the engine. Numbers to tune are the host's business and stay out.

## Raise by one when the meaning of something changes and nothing below can tell, such as a message that
## keeps its shape but says something else, or cargo placed by new code.
const REVISION: int = 1

## The numbers in world.json that decide where things are. The rest are looks and timing.
const WORLD_NUMBERS: Array[String] = [
	"seed", "max_height_change", "sea_depth", "dock_length", "dock_width", "dock_height", "radius",
	"square", "stray", "channel", "border_bend", "home_radius", "first_trip", "island_share",
]
## Files that say what the world and ships are shaped like, so all of each counts, apart from its looks.
const SHAPES: Array[String] = ["data/islands.json", "data/sea_biomes.json", "ships"]
const LOOKS: Array[String] = ["name", "about", "colors", "seabed"]
## Each PC's own business.
const OWN_DATA: Array[String] = ["settings.json"]
## Written by tools/export.ps1. A checkout has none.
const BUILD_FILE: String = "res://build.txt"
const LONGEST_BUILD: int = 40

static var _fingerprint: String = ""


static func fingerprint() -> String:
	if _fingerprint == "":
		_fingerprint = work_out()
	return _fingerprint


## The name of this build, shown to people.
static func build() -> String:
	var named: String = Options.text("build")
	if named == "" and FileAccess.file_exists(BUILD_FILE):
		named = FileAccess.get_file_as_string(BUILD_FILE).strip_edges()
	return "dev" if named == "" else named.left(LONGEST_BUILD)


## Always afresh. Everyone else asks fingerprint().
static func work_out(revision: int = REVISION) -> String:
	return digest(parts(), revision)


static func digest(lines: PackedStringArray, revision: int) -> String:
	var sorted: PackedStringArray = lines.duplicate()
	sorted.sort()
	return ("revision %d\n%s" % [revision, "\n".join(sorted)]).sha256_text().left(12)


## Everything that goes into it, one line each.
static func parts() -> PackedStringArray:
	var engine: Dictionary = Engine.get_version_info()
	var lines: PackedStringArray = ["engine %d.%d" % [engine["major"], engine["minor"]],
			"generator %d" % IslandGenerator.VERSION, "waves %s %s" % [WaveField.WAVES, WaveField.GRAVITY],
			"packed " + _packed_sample()]
	var calls: int = 0
	for path: String in _files("res://", ".gd"):
		var found: PackedStringArray = rpc_lines(path, load(path) as Script)
		calls += found.size()
		lines.append_array(found)
	for path: String in _files("res://data", ".json") + _files("res://ships", ".json"):
		var file: String = path.get_file()
		if file in OWN_DATA:
			continue
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		lines.append_array(name_lines(file, data))
		var place: String = path.trim_prefix("res://")
		if place in SHAPES or place.get_base_dir() in SHAPES:
			lines.append(shape_line(place, data))
		elif file == "world.json":
			lines.append(world_line(data))
	# A build that hides its scripts or data would match any other that does.
	if calls == 0 or not "\n".join(lines).contains("name items.json/"):
		printerr("Protocol: the game's scripts or data could not be listed")
		(Engine.get_main_loop() as SceneTree).quit(1)
	return lines


## The calls a script takes from other PCs: names, arguments and how they travel.
static func rpc_lines(path: String, script: Script) -> PackedStringArray:
	var config: Variant = script.get_rpc_config()
	var lines: PackedStringArray = []
	if not config is Dictionary or config.is_empty():
		return lines
	for method: Dictionary in script.get_script_method_list():
		if not config.has(StringName(method["name"])):
			continue
		var arguments: PackedStringArray = []
		for argument: Dictionary in method["args"]:
			arguments.append("%s:%d:%s:%s" % [argument["name"], argument["type"],
					argument["class_name"], argument["hint_string"]])
		var how: Dictionary = config[StringName(method["name"])]
		lines.append("rpc %s %s(%s) %d %d %s %d" % [path, method["name"], ", ".join(arguments),
				how["rpc_mode"], how["transfer_mode"], how["call_local"], how.get("channel", 0)])
	return lines


## The permanent names in a data file: every entry that has settings of its own, however deep.
static func name_lines(file: String, data: Variant, above: String = "") -> PackedStringArray:
	var lines: PackedStringArray = []
	if data is Dictionary:
		for key: String in data:
			var path: String = above + "/" + key
			if data[key] is Dictionary:
				lines.append("name " + file + path)
			lines.append_array(name_lines(file, data[key], path))
	return lines


static func shape_line(file: String, data: Variant) -> String:
	return "shape %s %s" % [file, JSON.stringify(_without_looks(data), "", true, true)]


static func world_line(world: Dictionary) -> String:
	var shaping: Dictionary = {}
	for key: String in WORLD_NUMBERS:
		shaping[key] = world.get(key)
	return "world " + JSON.stringify(shaping, "", true, true)


static func _without_looks(data: Variant) -> Variant:
	if data is Array:
		return data.map(_without_looks)
	if not data is Dictionary:
		return data
	var kept: Dictionary = {}
	for key: String in data:
		if not key in LOOKS:
			kept[key] = _without_looks(data[key])
	return kept


## One player and one ship with a different value in every place, packed. A change to what is sent,
## in what order or how precisely, changes these bytes.
static func _packed_sample() -> String:
	var player: PlayerState = PlayerState.new()
	player.id = 0x01020304
	player.time = 5.5
	player.mode = PlayerMotor.Mode.values().back()
	player.ship_id = 7
	player.position = Vector3(8.25, 9.25, 10.25)
	player.yaw = 1.0
	player.speed = 11.25
	player.airborne = true
	var ship: ShipState = ShipState.new()
	ship.id = 12
	ship.time = 13.5
	ship.position = Vector2(14.25, 15.25)
	ship.heading = 1.25
	ship.speed = 16.25
	ship.rudder = 0.5
	ship.sail = 0.25
	ship.anchored = true
	ship.wheel_holder = 0x05060708
	var info: PlayerInfo = PlayerInfo.new()
	return "%s %s %s" % [StateCodec.pack([player], [ship]).hex_encode(),
			",".join(PlayerMotor.Mode.keys()), ",".join(info.to_data().keys())]


## Every file of one kind in a folder and those inside it, as a checkout names them. An exported game
## lists a script as "x.gd.remap", and leaves the tests out, so those never count.
static func _files(folder: String, ending: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for file: String in DirAccess.get_files_at(folder):
		var title: String = file.trim_suffix(".remap")
		if title.ends_with(ending):
			found.append(folder.path_join(title))
	for inner: String in DirAccess.get_directories_at(folder):
		if not inner.begins_with(".") and not (folder == "res://" and inner == "tests"):
			found.append_array(_files(folder.path_join(inner), ending))
	return found
