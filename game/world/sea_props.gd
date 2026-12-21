class_name SeaProps
extends RefCounted
## Everything that stands in the sea, such as icebergs: where it is, and where ships can't float because of it.
## Needs nothing drawn or loaded. Remembers what it has worked out, so only one thread may use it.
## To add a kind, make its model in art/models/, name it under "props" in data/sea_biomes.json and run art/build.py.

const MODEL: String = "res://assets/models/%s.glb"
const SOLID: String = "res://assets/models/%s.json"
## The sea is looked up in squares this wide, in meters.
const TILE: float = 32.0

var _sea: SeaBiomes
var _rules: Array[SeaRule] = []
var _shapes: Dictionary[StringName, SolidShape] = {}
## For each rule, a square of its grid to the SeaProp in it, or null.
var _squares: Dictionary[SeaRule, Dictionary] = {}
var _tiles: Dictionary[Vector2i, Array] = {}


func _init(sea: SeaBiomes) -> void:
	_sea = sea
	for biome: SeaBiome in sea.biomes():
		for rule: SeaRule in biome.props:
			var issue: String = problem(rule)
			if issue != "":
				printerr("Sea props: ", issue)
				(Engine.get_main_loop() as SceneTree).quit(1)
				return
			_rules.append(rule)
			_squares[rule] = {}
			_shapes[rule.kind] = SolidShape.load_file(SOLID % rule.kind)


## Returns what is missing or wrong for a prop named in the data, or "".
static func problem(rule: SeaRule) -> String:
	var title: String = "sea_biomes.json: \"%s\": " % rule.biome
	if not ResourceLoader.exists(MODEL % rule.kind):
		return title + "there is no model called \"%s\"" % rule.kind
	var model: Node = (load(MODEL % rule.kind) as PackedScene).instantiate()
	var is_whole: bool = model is MeshInstance3D and model.get_child_count() == 0
	model.free()
	if not is_whole:
		return title + "\"%s\" must be a model with one part" % rule.kind
	if not FileAccess.file_exists(SOLID % rule.kind):
		return title + "\"%s\" has no solid shape: run python art/build.py" % rule.kind
	var radius: float = SolidShape.load_file(SOLID % rule.kind).radius
	if rule.room < radius:
		return title + "\"%s\": \"room\" must be at least %.1f, the size of its model" % [rule.kind, radius]
	# Things stand in the middle half of their square, so this keeps the room of each inside its own.
	if rule.spacing < 4.0 * rule.room:
		return title + "\"%s\": \"spacing\" must be at least %d, four times its \"room\"" % [rule.kind, ceili(4.0 * rule.room)]
	return ""


static func tile_at(point: Vector2) -> Vector2i:
	return Vector2i((point / TILE).floor())


## True where something solid reaches above -draft.
func is_blocked(point: Vector2, draft: float) -> bool:
	for prop: SeaProp in in_tile(tile_at(point)):
		if prop.top_at(point) > -draft:
			return true
	return false


## Everything that reaches into a tile.
func in_tile(tile: Vector2i) -> Array[SeaProp]:
	if not _tiles.has(tile):
		_tiles[tile] = _find(tile)
	return _tiles[tile]


## Everything that reaches within this distance of a place.
func near(at: Vector2, reach: float) -> Array[SeaProp]:
	var found: Dictionary[SeaProp, bool] = {}
	var first: Vector2i = tile_at(at - Vector2.ONE * reach)
	var last: Vector2i = tile_at(at + Vector2.ONE * reach)
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			for prop: SeaProp in in_tile(Vector2i(x, z)):
				if prop.position.distance_to(at) <= reach + prop.shape.radius:
					found[prop] = true
	return found.keys()


func _find(tile: Vector2i) -> Array[SeaProp]:
	var found: Array[SeaProp] = []
	var area: Rect2 = Rect2(Vector2(tile) * TILE, Vector2.ONE * TILE)
	for rule: SeaRule in _rules:
		var first: Vector2i = Vector2i((area.position / rule.spacing).floor())
		var last: Vector2i = Vector2i((area.end / rule.spacing).floor())
		for x: int in range(first.x, last.x + 1):
			for z: int in range(first.y, last.y + 1):
				var prop: SeaProp = _in_square(rule, Vector2i(x, z))
				if prop != null and prop.position.clamp(area.position, area.end).distance_to(prop.position) < prop.shape.radius:
					found.append(prop)
	return found


func _in_square(rule: SeaRule, square: Vector2i) -> SeaProp:
	var known: Dictionary = _squares[rule]
	if not known.has(square):
		var spot: SeaSpot = _sea.spot_in(rule, square)
		known[square] = SeaProp.new(spot, _shapes[rule.kind]) if spot != null else null
	return known[square]
