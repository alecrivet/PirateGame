class_name SeaThings
extends Node
## Lets what stands in the sea take part, such as icebergs: data/prop_things.json says which props,
## and what kind of thing each is. Only the host does this, and only near players.
## A prop's id is where the seed put it, so every PC can tell where it is.

const PATH: String = "res://data/prop_things.json"
## Seconds between looks around.
const LOOK_EVERY: float = 1.0

static var _kinds: Dictionary[StringName, Dictionary] = {}

var game: Game
## What stands in the sea. Taken from the world, unless a test gives its own.
var props: SeaProps

var _since_look: float = LOOK_EVERY
## Those taking part now.
var _awake: Dictionary[StringName, bool] = {}
var _ids: Dictionary[SeaProp, StringName] = {}


func _init(owner_game: Game) -> void:
	name = "SeaThings"
	game = owner_game
	game.net.left.connect(func(_reason: String) -> void:
		_awake.clear()
		_since_look = LOOK_EVERY)


## By prop kind: the "thing" it is, and how many times bigger than on a pirate its "looks" are.
static func kinds() -> Dictionary[StringName, Dictionary]:
	if _kinds.is_empty():
		var text: String = FileAccess.get_file_as_string(PATH)
		var issue: String = check_text(text)
		if issue != "":
			printerr("Sea things: ", issue)
			(Engine.get_main_loop() as SceneTree).quit(1)
			return {}
		var found: Dictionary = JSON.parse_string(text)
		for id: String in found:
			_kinds[StringName(id)] = found[id]
	return _kinds


## Returns the first mistake, or "".
static func check_text(text: String) -> String:
	var json: JSON = JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return "prop_things.json must hold a list of named props"
	for id: String in json.data:
		var entry: Variant = json.data[id]
		var title: String = "prop_things.json: \"%s\"" % id
		if not entry is Dictionary or entry.size() != 2 or not (entry as Dictionary).has_all(["thing", "looks"]):
			return title + " must have a thing and looks"
		if not entry["thing"] is String or ThingCatalog.kind(StringName(entry["thing"])) == null:
			return title + ": there is no thing called \"%s\"" % entry["thing"]
		if not entry["looks"] is float or entry["looks"] <= 0.0:
			return title + ": \"looks\" must be a number above 0"
		if not SeaBiomeCatalog.biomes().values().any(func(biome: SeaBiome) -> bool:
				return biome.props.any(func(rule: SeaRule) -> bool: return rule.kind == StringName(id))):
			return title + ": no sea has a prop called that"
	return ""


## Where the seed put the prop with this id, or null if it isn't one.
static func spot(sea: SeaBiomes, id: StringName) -> SeaSpot:
	var parts: PackedStringArray = String(id).split("/")
	if parts.size() != 3:
		return null
	for biome: SeaBiome in sea.biomes():
		for rule: SeaRule in biome.props:
			if biome.id == StringName(parts[0]) and rule.kind == StringName(parts[1]):
				return sea.spot_in(rule, Vector2i(parts[2].get_slice(",", 0).to_int(), parts[2].get_slice(",", 1).to_int()))
	return null


## The ids of those taking part now.
func awake() -> Array[StringName]:
	return _awake.keys()


func _physics_process(delta: float) -> void:
	if not game.net.is_active() or not game.net.is_host() or not game.net.features.on(&"conditions"):
		return
	_since_look += delta
	if _since_look < LOOK_EVERY:
		return
	_since_look = 0.0
	if props == null and game.ground is World:
		props = (game.ground as World).props
	if props != null:
		_look_around()


func _look_around() -> void:
	var near: Dictionary[StringName, SeaProp] = {}
	for player: int in game.net.players:
		var place: Vector3 = game.conditions.place_of(player)
		if not place.is_finite():
			continue
		for prop: SeaProp in props.near(Vector2(place.x, place.z), Tuning.number("matter.sea_wake_distance")):
			if kinds().has(prop.kind):
				near[_id(prop)] = prop
	for id: StringName in near:
		if not _awake.has(id):
			_awake[id] = true
			var at: Vector3 = Vector3(near[id].position.x, 0.0, near[id].position.y)
			game.conditions.add(id, StringName(kinds()[near[id].kind]["thing"]), func() -> Vector3: return at)
	# One with something the matter stays until it's over, however far everyone goes.
	for id: StringName in _awake.keys():
		if not near.has(id) and game.conditions.on_thing(id).levels.is_empty():
			_awake.erase(id)
			game.conditions.remove(id)


## SeaSpot.key(). A prop doesn't say which square it came from, so ask the sea again, once.
func _id(prop: SeaProp) -> StringName:
	if not _ids.has(prop):
		for biome: SeaBiome in game.ground.sea.biomes():
			for rule: SeaRule in biome.props:
				if rule.kind != prop.kind:
					continue
				var found: SeaSpot = game.ground.sea.spot_in(rule, Vector2i((prop.position / rule.spacing).floor()))
				if found != null and found.position == prop.position:
					_ids[prop] = found.key()
	return _ids[prop]
