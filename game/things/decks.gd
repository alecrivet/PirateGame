class_name Decks
extends Node
## Puts every ship's deck among the things, says who is standing on which part, and shows what's on it.
## The host runs the first two. Every PC draws from the conditions it already knows.

## How far above or below the deck feet may be and still touch it, in meters.
const FOOTING: float = 0.15
const TILE: float = 0.25
const THIN: float = 0.03

var game: Game

## For each ship, where its sections are.
var _sections: Dictionary[int, Array] = {}
## Host only: the ships whose decks are things by now.
var _added: Dictionary[int, bool] = {}
## What is drawn on each section, as the levels it was drawn from.
var _drawn: Dictionary[StringName, Dictionary] = {}
var _stains: Dictionary[StringName, Array] = {}


func _init(owner_game: Game) -> void:
	name = "Decks"
	game = owner_game
	game.drawn.connect(_draw)
	game.net.left.connect(func(_reason: String) -> void:
		_sections.clear()
		_added.clear()
		_drawn.clear()
		_stains.clear())


func sections(ship_id: int) -> Array[Rect2]:
	if not _sections.has(ship_id):
		_sections[ship_id] = DeckSections.of(game.ships[ship_id].layout, Tuning.number("matter.deck_section"))
	var found: Array[Rect2] = []
	found.assign(_sections[ship_id])
	return found


## The id of the section at this spot on a ship, or empty.
func at(ship_id: int, local: Vector3) -> StringName:
	var found: int = DeckSections.under(sections(ship_id), local)
	return DeckSections.id(ship_id, found) if found >= 0 else &""


func _physics_process(_delta: float) -> void:
	if not game.net.is_active() or not game.net.is_host():
		return
	for ship_id: int in game.ships:
		if not _added.has(ship_id):
			_add(game.ships[ship_id])
	for id: int in game.net.players:
		var under: Array[StringName] = []
		var state: PlayerState = game.state_of(id)
		if state != null and state.mode == PlayerMotor.Mode.ABOARD and game.ships.has(state.ship_id):
			var deck_height: float = game.ships[state.ship_id].layout.deck_height
			if absf(state.position.y - deck_height) <= FOOTING and at(state.ship_id, state.position) != &"":
				under.append(at(state.ship_id, state.position))
		game.conditions.touch(ConditionWorld.player(id), under)


func _add(ship: Ship) -> void:
	_added[ship.state.id] = true
	var pieces: Array[Rect2] = sections(ship.state.id)
	for i: int in pieces.size():
		var middle: Vector2 = pieces[i].get_center()
		var local: Vector3 = Vector3(middle.x, ship.layout.deck_height, middle.y)
		game.conditions.add(DeckSections.id(ship.state.id, i), &"deck",
				func() -> Vector3: return ship.pose() * local)


# --- Showing it ---

func _draw() -> void:
	for ship: Ship in game.ships.values():
		var pieces: Array[Rect2] = sections(ship.state.id)
		for i: int in pieces.size():
			var id: StringName = DeckSections.id(ship.state.id, i)
			var levels: Dictionary = game.conditions.on_thing(id).levels
			if levels != _drawn.get(id, {}):
				_drawn[id] = levels.duplicate()
				_stain(ship, id, pieces[i], levels)


## Flat tiles in the colors of each condition's look, more of them the higher its level. They're
## children of the ship, so they go where it goes, and lie the same way on every PC.
func _stain(ship: Ship, id: StringName, piece: Rect2, levels: Dictionary) -> void:
	for old: Node in _stains.get(id, []):
		old.free()
	_stains[id] = []
	var layer: int = 0
	for condition: StringName in levels:
		var look: CPUParticles3D = EffectCatalog.create(ConditionCatalog.kind(condition).look)
		var colors: PackedColorArray = look.color_initial_ramp.colors
		look.free()
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = hash("%s/%s" % [id, condition])
		var spots: Array[Vector3] = _puddle(ship, piece, layer, rng, int(Tuning.number("matter.stain_tiles")) * levels[condition])
		layer += 1
		var many: MultiMesh = MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		var tile: BoxMesh = BoxMesh.new()
		tile.size = Vector3(TILE, THIN, TILE)
		var paint: StandardMaterial3D = StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.roughness = 0.7
		tile.material = paint
		many.mesh = tile
		many.instance_count = spots.size()
		for i: int in spots.size():
			many.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i]))
			many.set_instance_color(i, colors[i % colors.size()])
		var stain: MultiMeshInstance3D = MultiMeshInstance3D.new()
		stain.name = "Stain_%s_%s" % [String(id).replace("/", "_"), condition]
		stain.multimesh = many
		stain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ship.add_child(stain)
		_stains[id].append(stain)


## Where the tiles lie: the nearest to the middle of the section, with a ragged edge, so it reads
## as one puddle that grows.
func _puddle(ship: Ship, piece: Rect2, layer: int, rng: RandomNumberGenerator, count: int) -> Array[Vector3]:
	var middle: Vector2 = piece.get_center() + Vector2(rng.randf_range(-TILE, TILE), rng.randf_range(-TILE, TILE))
	var found: Array[Array] = []
	for x: int in int(piece.size.x / TILE):
		for z: int in int(piece.size.y / TILE):
			var at_tile: Vector2 = piece.position + Vector2(x + 0.5, z + 0.5) * TILE
			var spot: Vector3 = Vector3(at_tile.x, ship.layout.deck_height + THIN / 2.0 + layer * 0.004, at_tile.y)
			# Not out past the rail, where a section at the bow or stern overhangs.
			if ship.layout.boxes.any(func(box: AABB) -> bool: return box.grow(0.001).has_point(spot - Vector3.UP * (THIN + 0.02))):
				found.append([at_tile.distance_to(middle) + rng.randf() * TILE * 2.0, spot])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var spots: Array[Vector3] = []
	for i: int in mini(count, found.size()):
		spots.append(found[i][1])
	return spots
