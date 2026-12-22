class_name EmoteCatalog
extends RefCounted
## Every emote, read from data/emotes.json and checked for mistakes. To add one, add an entry.

const PATH: String = "res://data/emotes.json"
const KEYS: Array[String] = ["name", "sound", "stays", "seconds", "moves"]
const LONGEST: float = 20.0
## An emote that happens once doesn't stop anyone from walking, so it leaves these alone.
const FOR_STANDING_STILL: Array[StringName] = [&"whole", &"lift", &"leg_left", &"leg_right"]

static var _kinds: Dictionary[StringName, EmoteKind] = {}


## In the order of the file, which is also their order on the wheel.
static func kinds() -> Dictionary[StringName, EmoteKind]:
	if _kinds.is_empty():
		var text: String = FileAccess.get_file_as_string(PATH)
		var issue: String = check_text(text)
		if issue != "":
			printerr("Emotes: ", issue)
			(Engine.get_main_loop() as SceneTree).quit(1)
			return _kinds
		var entries: Dictionary = JSON.parse_string(text)
		for id: String in entries:
			_kinds[StringName(id)] = _read(StringName(id), entries[id])
	return _kinds


## Null if there is no such emote.
static func kind(id: StringName) -> EmoteKind:
	return kinds().get(id)


## Returns the first mistake, or "".
static func check_text(text: String) -> String:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return "emotes.json is not valid JSON (line %d: %s)" % [json.get_error_line() + 1, json.get_error_message()]
	if not json.data is Dictionary:
		return "emotes.json must hold a list of named emotes"
	for id: String in json.data:
		var issue: String = _problem(json.data[id])
		if issue != "":
			return "emotes.json: \"%s\"%s" % [id, issue]
	return ""


static func _read(id: StringName, settings: Dictionary) -> EmoteKind:
	var found: EmoteKind = EmoteKind.new()
	found.id = id
	found.title = settings["name"]
	found.sound = settings["sound"]
	found.stays = settings["stays"]
	found.seconds = settings["seconds"]
	for move: Dictionary in settings["moves"]:
		found.times.append(move["at"])
		var pose: Dictionary[StringName, Vector3] = {}
		for part: String in move:
			if part == "lift":
				pose[&"lift"] = Vector3(0.0, move[part], 0.0)
			elif part != "at":
				pose[StringName(part)] = Vector3(move[part][0], move[part][1], move[part][2])
		found.poses.append(pose)
	return found


## Continues a sentence that starts with the emote's name.
static func _problem(emote: Variant) -> String:
	if not emote is Dictionary:
		return " must be a list of settings"
	var settings: Dictionary = emote
	for key: String in KEYS:
		if not settings.has(key):
			return " has no \"%s\"" % key
	for key: String in settings:
		if not key in KEYS:
			return " has an unknown setting called \"%s\"" % key
	if not settings["name"] is String or settings["name"] == "":
		return " must have a name"
	if not settings["sound"] is String:
		return ": \"sound\" must be text"
	if settings["sound"] != "" and not ResourceLoader.exists("res://assets/sounds/%s.wav" % settings["sound"]):
		return ": there is no sound called \"%s\"" % settings["sound"]
	if not settings["stays"] is bool:
		return ": \"stays\" must be true or false"
	if not settings["seconds"] is float or settings["seconds"] <= 0.0 or settings["seconds"] > LONGEST:
		return ": \"seconds\" must be more than 0, and at most %d" % int(LONGEST)
	if not settings["moves"] is Array or settings["moves"].is_empty():
		return " has no moves"
	return _moves_problem(settings["moves"], settings["seconds"], settings["stays"])


static func _moves_problem(moves: Array, seconds: float, stays: bool) -> String:
	var last: float = -1.0
	for move: Variant in moves:
		if not move is Dictionary or not move.get("at") is float:
			return ": every move must say when, as \"at\""
		if move["at"] <= last or move["at"] > seconds or (last < 0.0 and move["at"] != 0.0):
			return ": moves must start at 0, in order, and be over within its \"seconds\""
		last = move["at"]
		if move.size() != moves[0].size() or not move.has_all(moves[0].keys()):
			return ": every move must name the same parts"
		for part: String in move:
			if part == "at":
				continue
			if not StringName(part) in PirateVisual.PARTS:
				return ": pirates have no part called \"%s\"" % part
			if not stays and StringName(part) in FOR_STANDING_STILL:
				return ": only an emote that stays can move \"%s\", as people walk during the others" % part
			if part == "lift":
				if not move[part] is float:
					return ": \"lift\" must be a number"
			elif not move[part] is Array or move[part].size() != 3 or not move[part].all(func(n: Variant) -> bool: return n is float):
				return ": \"%s\" must be three angles" % part
	if stays and moves.size() > 1 and not _comes_round(moves[0], moves[-1], seconds):
		return ": it repeats, so its last move must be at its \"seconds\" and the same as its first"
	return ""


## A whole turn ends where it started.
static func _comes_round(first: Dictionary, last: Dictionary, seconds: float) -> bool:
	if last["at"] != seconds:
		return false
	for part: String in first:
		if part == "lift" and first[part] != last[part]:
			return false
		if first[part] is Array:
			for i: int in 3:
				if fposmod(first[part][i] - last[part][i], 360.0) != 0.0:
					return false
	return true
