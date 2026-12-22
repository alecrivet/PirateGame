extends TestCase

const SEEDS: int = 8
const DOCK: Vector2 = Vector2(30.0, -20.0)
const TWO: String = """{
	"thick": {"name": "Thick", "patch_size": 200.0, "share": 0.4, "clear_of_dock": 100.0, "ship_pace": 0.5, "swim_pace": 0.25,
		"sight": 20.0, "light_depth": 10.0, "drift": ["sea_specks"], "colors": ["#000000", "#111111", "#222222", "#333333", "#444444"],
		"props": {"post": {"name": "Thing", "spacing": 40.0, "chance": 0.8, "depth": 3.0, "room": 5.0}}, "creatures": {}},
	"cold": {"name": "Cold", "patch_size": 300.0, "share": 0.4, "clear_of_dock": 100.0, "ship_pace": 1.0, "swim_pace": 0.5,
		"sight": 20.0, "light_depth": 10.0, "drift": ["sea_specks"], "colors": ["#000000", "#111111", "#222222", "#333333", "#444444"], "props": {}, "creatures": {}}
}"""


func _open(_point: Vector2, _draft: float) -> bool:
	return false


func _sea(world_seed: int, is_land: Callable = _open) -> SeaBiomes:
	return SeaBiomes.new(world_seed, DOCK, is_land, SeaBiomeCatalog.parse(TWO))


## Places all over a 4 km square.
func _places() -> Array[Vector2]:
	var found: Array[Vector2] = []
	for x: int in range(-2000, 2000, 50):
		for z: int in range(-2000, 2000, 50):
			found.append(Vector2(x, z))
	return found


func test_the_same_seed_gives_the_same_sea() -> void:
	var first: SeaBiomes = _sea(7)
	var again: SeaBiomes = _sea(7)
	var other: SeaBiomes = _sea(8)
	var differs: bool = false
	var places: Array[Vector2] = _places()
	var backward: Array[Vector2] = places.duplicate()
	backward.reverse()
	var seen: Dictionary[Vector2, float] = {}
	for at: Vector2 in backward:
		seen[at] = again.amount(&"thick", at)
	for at: Vector2 in places:
		if first.amount(&"thick", at) != seen[at]:
			equal(first.amount(&"thick", at), seen[at], "amount at %s" % at)
			return
		differs = differs or first.amount(&"thick", at) != other.amount(&"thick", at)
	check(differs, "another seed gives another sea")


func test_covers_about_its_share() -> void:
	for world_seed: int in SEEDS:
		var sea: SeaBiomes = _sea(world_seed)
		for id: StringName in [&"thick", &"cold"]:
			var inside: int = 0
			for at: Vector2 in _places():
				inside += int(sea.amount(id, at) > 0.0)
			near(inside / float(_places().size()), 0.4, 0.12, "share of %s, seed %d" % [id, world_seed])


func test_stays_clear_of_the_dock() -> void:
	for world_seed: int in SEEDS:
		var sea: SeaBiomes = _sea(world_seed)
		for i: int in 200:
			var at: Vector2 = DOCK + Vector2.from_angle(i * 0.7) * (i % 100)
			if sea.amount(&"thick", at) != 0.0 or sea.ship_pace(at) != 1.0:
				check(false, "seed %d has a biome %d m from the dock" % [world_seed, i % 100])


func test_biomes_mix() -> void:
	for world_seed: int in SEEDS:
		var sea: SeaBiomes = _sea(world_seed)
		var both: Array[Vector2] = _places().filter(func(at: Vector2) -> bool:
			return sea.amount(&"thick", at) == 1.0 and sea.amount(&"cold", at) == 1.0)
		check(not both.is_empty(), "seed %d has no place with both" % world_seed)
		if not both.is_empty():
			near(sea.swim_pace(both[0]), 0.125, 0.0001, "both slow a swimmer")
			near(sea.ship_pace(both[0]), 0.5, 0.0001, "one slows a ship")


func test_spots_keep_to_their_biome_and_apart() -> void:
	for world_seed: int in SEEDS:
		var sea: SeaBiomes = _sea(world_seed)
		var rule: SeaRule = sea.biomes()[0].props[0]
		var spots: Array[SeaSpot] = sea.spots_near(rule, Vector2(400.0, 0.0), 600.0)
		check(spots.size() > 20, "seed %d has only %d spots" % [world_seed, spots.size()])
		for spot: SeaSpot in spots:
			check(sea.amount(&"thick", spot.position) > 0.0, "seed %d: %s is outside its biome" % [world_seed, spot.key()])
			var again: SeaSpot = sea.spot_in(rule, spot.square)
			equal(again.position, spot.position, "seed %d: %s moved" % [world_seed, spot.key()])
			for other: SeaSpot in spots:
				if other.square != spot.square and other.position.distance_to(spot.position) < rule.spacing / 2.0 - 0.01:
					check(false, "seed %d: %s and %s are too close" % [world_seed, spot.key(), other.key()])


func test_spots_need_deep_water_around_them() -> void:
	# Land everywhere west of x = 400, sloping down to the east.
	var slope: Callable = func(point: Vector2, draft: float) -> bool: return (400.0 - point.x) * 0.1 > -draft
	var sea: SeaBiomes = _sea(3, slope)
	var spots: Array[SeaSpot] = sea.spots_near(sea.biomes()[0].props[0], Vector2(400.0, 0.0), 500.0)
	check(not spots.is_empty(), "there are some in deep water")
	for spot: SeaSpot in spots:
		check(spot.position.x >= 435.0, "%s is too close to land" % spot.position)


func test_a_plain_sea_changes_nothing() -> void:
	var sea: SeaBiomes = SeaBiomes.plain()
	equal(sea.biomes().size(), 0, "biomes")
	equal(sea.ship_pace(Vector2(900.0, 900.0)), 1.0, "ship pace")
	equal(sea.swim_pace(Vector2(900.0, 900.0)), 1.0, "swim pace")


func test_the_real_file_is_right() -> void:
	equal(SeaBiomeCatalog.check_text(FileAccess.get_file_as_string(SeaBiomeCatalog.PATH)), "", "sea_biomes.json")
	check(SeaBiomeCatalog.biomes().size() >= 2, "it has biomes")


func test_mistakes_in_the_file_are_named() -> void:
	equal(SeaBiomeCatalog.check_text(TWO), "", "the example is right")
	for change: Array in [
		["\"share\": 0.4, ", "", "thick\" has no \"share\""],
		["\"share\": 0.4", "\"share\": 1.4", "\"share\" must be a number from 0.0 to 1.0"],
		["\"share\": 0.4", "\"share\": \"lots\"", "\"share\" must be a number"],
		["\"share\"", "\"shair\": 1.0, \"share\"", "unknown setting called \"shair\""],
		["\"#111111\", ", "", "a list of 5 colors"],
		["#222222", "greenish", "\"greenish\" is not a color"],
		["\"depth\": 3.0, ", "", "\"post\" has no \"depth\""],
		["}}, \"creatures\": {}},", "}}},", "thick\" has no \"creatures\""],
		["\"sight\": 20.0, ", "", "thick\" has no \"sight\""],
		["\"light_depth\": 10.0", "\"light_depth\": 0.0", "\"light_depth\" must be a number from 1.0"],
		["[\"sea_specks\"]", "[\"sea_spekcs\"]", "no effect called \"sea_spekcs\""],
		["[\"sea_specks\"]", "[]", "\"drift\" must be a list of effects"],
		["{", "", "not valid JSON"],
	]:
		var at: int = TWO.find(change[0])
		check(at >= 0, "the example has %s" % change[0])
		var issue: String = SeaBiomeCatalog.check_text(TWO.substr(0, at) + change[1] + TWO.substr(at + (change[0] as String).length()))
		check(issue.contains(change[2]), "expected a message with '%s', got '%s'" % [change[2], issue])


func test_the_plain_sea_is_checked_too() -> void:
	var text: String = FileAccess.get_file_as_string(SeaBiomeCatalog.PLAIN_PATH)
	equal(SeaBiomeCatalog.check_plain_text(text), "", "plain_sea.json")
	equal(SeaBiomeCatalog.plain().colors.size(), SeaBiomeCatalog.COLORS, "colors")
	equal(SeaBiomeCatalog.check_plain_text(text.replace("sight", "sihgt")), "plain_sea.json has no \"sight\"", "typo")
	equal(SeaBiomeCatalog.check_plain_text(text.replace("{", "{\"share\": 0.5,")), "plain_sea.json has an unknown setting called \"share\"", "not a biome")


func test_thick_water_slows_a_ship() -> void:
	var state: ShipState = ShipState.new()
	state.sail = 1.0
	state.speed = 10.0
	var model: SailModel = SailModel.new(ShipLayout.load_file("res://ships/sloop_layout.json"))
	for i: int in 60 * 40:
		model.step(state, 1.0 / 60.0, func(_point: Vector2) -> bool: return false, 0.5)
	near(state.speed, 5.0, 0.1, "speed at half pace")


func test_the_real_world_has_biomes_near_the_dock() -> void:
	var world: World = World.new()
	var dock: Vector3 = world.dock_transform().origin
	for biome: SeaBiome in world.sea.biomes():
		var closest: float = INF
		for i: int in 20000:
			var away: float = 20.0 + i * 0.05
			if world.sea.amount(biome.id, Vector2(dock.x, dock.z) + Vector2.from_angle(i * 2.4) * away) == 1.0:
				closest = away
				break
		check(closest < 500.0, "%s is %f m from the dock" % [biome.id, closest])
		print("%s starts %d m from the dock" % [biome.id, int(closest)])
	world.free()
