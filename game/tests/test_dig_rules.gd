extends TestCase
## What a shovel may do to the land, with no game around it.

const SEED: int = 1
const DIG := DigRules.Action.DIG
const RAISE := DigRules.Action.RAISE
const LEVEL := DigRules.Action.LEVEL

var land: TerrainData
var rules: DigRules
var pack: Storage


func before_each() -> void:
	land = TerrainData.new(IslandGenerator.new(SEED))
	rules = DigRules.new(land, land.generator.dock_transform())
	pack = Storage.new(24)


## A column well inland made of this, with neighbors of the same height unless it's a cliff.
func _column(surface: IslandGenerator.Surface) -> Vector2i:
	var inland: Vector3 = land.generator.dock_transform() * Vector3(0, 0, 40)
	var center: Vector2i = Vector2i(floori(inland.x), floori(inland.z))
	for x: int in range(-60, 60):
		for z: int in range(-60, 60):
			var column: Vector2i = center + Vector2i(x, z)
			var level: bool = TerrainData.SIDES.all(func(side: Vector2i) -> bool:
				return land.height(column.x + side.x, column.y + side.y) == land.height(column.x, column.y))
			if (level or surface == IslandGenerator.Surface.ROCK) and land.surface(column.x, column.y) == surface and _plan(DIG, column).refusal == "":
				return column
	check(false, "seed %d has no such column" % SEED)
	return Vector2i.ZERO


func _beside(column: Vector2i) -> Vector3:
	return Vector3(column.x + 1.5, land.height(column.x + 1, column.y), column.y + 0.5)


func _plan(action: DigRules.Action, column: Vector2i) -> DigRules.Plan:
	return rules.plan(action, column, _beside(column), pack)


## Does what the host does. Returns why not, or "".
func _do(action: DigRules.Action, column: Vector2i) -> String:
	var plan: DigRules.Plan = _plan(action, column)
	if plan.refusal != "":
		return plan.refusal
	if plan.adds():
		pack.take(pack.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.kind == plan.item), 1)
	else:
		equal(pack.add(ItemStack.new(plan.item, 1)), 0, "fits")
	check(land.set_column(column.x, column.y, plan.after, plan.surface), "the land allows it")
	return ""


func test_every_surface_is_an_item() -> void:
	equal(DigRules.problem_with(ItemCatalog.kinds().values()), "", "items.json")
	var sand: ItemKind = ItemCatalog.kind(&"sand")
	equal(DigRules.problem_with([sand]), "no item is the ground \"grass\", so digging it would give nothing", "one missing")
	equal(DigRules.problem_with([sand, sand]), "\"sand\" and \"sand\" are both the ground \"sand\"", "one twice")
	var gun: ItemKind = ItemKind.new()
	gun.id = &"blunderbuss"
	gun.dig_seconds = 1.0
	equal(DigRules.problem_with([gun]), "\"blunderbuss\" both digs and shoots, with the same button", "one click does one thing")


func test_mistakes_name_the_item() -> void:
	var good: Dictionary = {"name": "Mud", "category": "material", "weight": 1, "stack": 6, "model": "item_dirt", "about": "Wet.",
			"dig_seconds": 0.5, "ground": {"surfaces": ["sand"], "look": "dug_sand", "sound": "dig_soft"}}
	var wrong: Dictionary[String, Array] = {
		"\"dig_seconds\" must be a number above 0": ["dig_seconds", 0],
		"\"ground\" must be \"surfaces\", a \"look\" and a \"sound\"": ["ground", {"surfaces": ["sand"]}],
		"\"ground\": there is no surface called \"cheese\"": ["ground", {"surfaces": ["cheese"], "look": "dug_sand", "sound": "dig_soft"}],
		"\"ground\": there is no burst called \"soot\" in effects.json": ["ground", {"surfaces": ["sand"], "look": "soot", "sound": "dig_soft"}],
		"\"ground\": there is no sound called \"moo\"": ["ground", {"surfaces": ["sand"], "look": "dug_sand", "sound": "moo"}],
	}
	equal(ItemCatalog.check_text(JSON.stringify({"mud": good})), "", "a good one")
	for message: String in wrong:
		var bad: Dictionary = good.duplicate()
		bad[wrong[message][0]] = wrong[message][1]
		equal(ItemCatalog.check_text(JSON.stringify({"mud": bad})), "items.json: \"mud\": " + message, "message")


func test_digging_gives_what_the_land_is_made_of() -> void:
	for pair: Array in [[IslandGenerator.Surface.SAND, &"sand"], [IslandGenerator.Surface.GRASS, &"dirt"], [IslandGenerator.Surface.ROCK, &"stone"]]:
		var column: Vector2i = _column(pair[0])
		var before: int = land.height(column.x, column.y)
		for i: int in 8:
			equal(_do(DIG, column), "", "block %d" % i)
		equal(_do(DIG, column), "Too hard to dig any deeper", "the ninth")
		equal([land.height(column.x, column.y), pack.total(pair[1])], [before - 8, 8], "%s" % pair[1])


func test_piling_up_uses_the_first_in_the_backpack() -> void:
	var column: Vector2i = _column(IslandGenerator.Surface.GRASS)
	equal(_do(RAISE, column), "Nothing to pile up. Dig some first", "empty hands")
	pack.add(ItemStack.new(&"rum", 1))
	pack.add(ItemStack.new(&"stone", 9))
	pack.add(ItemStack.new(&"dirt", 9))
	for i: int in 8:
		equal(_do(RAISE, column), "", "block %d" % i)
	equal(_do(RAISE, column), "It won't pile any higher", "the ninth")
	equal([pack.total(&"stone"), pack.total(&"dirt"), pack.total(&"rum")], [1, 9, 1], "used the stone")
	equal(land.surface(column.x, column.y), IslandGenerator.Surface.ROCK, "a wall of stone")
	pack.take(1, 1)
	equal(_do(DIG, column), "", "takes one off")
	pack.take(1, 1)
	equal(_do(RAISE, column), "Only more stone sticks to this", "one material to a pile")


## Otherwise a hole filled with sand could be dug up again as stone.
func test_no_digging_turns_one_material_into_another() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 15
	var columns: Array[Vector2i] = [_column(IslandGenerator.Surface.SAND), _column(IslandGenerator.Surface.GRASS), _column(IslandGenerator.Surface.ROCK)]
	for kind: StringName in [&"sand", &"dirt", &"stone"]:
		pack.add(ItemStack.new(kind, 40))
	for i: int in 3000:
		var column: Vector2i = columns[random.randi_range(0, 2)]
		if random.randi_range(0, 20) == 0:
			pack.sort()
		_do(RAISE if random.randf() < 0.5 else DIG, column)
	for round_: int in 2:
		for column: Vector2i in columns:
			while land.height(column.x, column.y) != land.generator.height(column.x, column.y):
				var back: String = _do(DIG if land.height(column.x, column.y) > land.generator.height(column.x, column.y) else RAISE, column)
				if back != "":
					break
	equal([pack.total(&"sand"), pack.total(&"dirt"), pack.total(&"stone")], [40, 40, 40], "all put back")
	check(land.changes().is_empty(), "the island is as it was")


func test_the_harbor_stays_open() -> void:
	var dock: Transform3D = land.generator.dock_transform()
	pack.add(ItemStack.new(&"sand", 20))
	for spot: Vector3 in [Vector3(0, 0, -8), Vector3(0, 0, 2), Vector3(-6, 0, -14), Vector3(6, 0, -20)]:
		var at: Vector3 = dock * spot
		for action: DigRules.Action in [DIG, RAISE]:
			equal(_plan(action, Vector2i(floori(at.x), floori(at.z))).refusal, "The dock needs this ground", "at %s" % spot)
	var inland: Vector3 = dock * Vector3(0, 0, 8)
	equal(_plan(DIG, Vector2i(floori(inland.x), floori(inland.z))).refusal, "", "behind the beach")


func test_reach() -> void:
	var column: Vector2i = _column(IslandGenerator.Surface.GRASS)
	var middle: Vector3 = Vector3(column.x + 0.5, 0, column.y + 0.5)
	equal(rules.plan(DIG, column, middle + Vector3(4.5, 0, 0), pack).refusal, "Too far away", "too far")
	equal(rules.plan(DIG, column, middle + Vector3(4.5, 0, 0), pack, 1.0).refusal, "", "the host is lenient")
	equal(rules.plan(DIG, column, middle + Vector3(2, -16, 0), pack).refusal, "", "from the bottom of the deepest hole")


func test_aiming() -> void:
	var column: Vector2i = _column(IslandGenerator.Surface.GRASS)
	var top: int = land.height(column.x, column.y)
	for x: int in range(-6, 7):
		for z: int in range(-6, 7):
			var there: Vector2i = column + Vector2i(x, z)
			var natural: int = land.generator.height(there.x, there.y)
			land.set_column(there.x, there.y, clampi(top, natural - 8, natural + 8), IslandGenerator.Surface.GRASS)
	var eye: Vector3 = Vector3(column.x + 0.5, top + 1.7, column.y + 0.5)
	equal(rules.aim(eye, Vector3.DOWN), column, "at your own feet")
	equal(rules.aim(eye, Vector3(1.0, -0.8, 0).normalized()), column + Vector2i(2, 0), "two ahead")
	equal(rules.aim(eye, Vector3(1.0, -0.05, 0).normalized()), column + Vector2i(4, 0), "far away means as far as you reach")
	equal(rules.aim(eye, Vector3(-1.0, 0.2, 0).normalized()), DigRules.NOWHERE, "the sky")
	land.set_column(column.x, column.y - 2, top + 4, IslandGenerator.Surface.GRASS)
	equal(rules.aim(eye, Vector3(0, 0.1, -1.0).normalized()), column + Vector2i(0, -2), "a wall in the way")
	equal(rules.aim(eye, Vector3(0, 0.0, -1.0)), column + Vector2i(0, -2), "looking straight ahead")


func test_leveling() -> void:
	var column: Vector2i = _column(IslandGenerator.Surface.GRASS)
	var top: int = land.height(column.x, column.y)
	equal(rules.toward(column, top + 1.0), RAISE, "from above")
	equal(rules.toward(column, top - 2.0), DIG, "from below")
	equal(rules.toward(column, top + 0.05), LEVEL, "already")


func test_who_would_be_buried() -> void:
	var block: Vector3i = Vector3i(4, 2, 7)
	check(DigRules.would_bury(Vector3(4.5, 2, 7.5), block), "standing there")
	check(DigRules.would_bury(Vector3(5.2, 2, 7.5), block), "half in it")
	check(DigRules.would_bury(Vector3(4.5, 0.5, 7.5), block), "head in it")
	check(not DigRules.would_bury(Vector3(5.4, 2, 7.5), block), "beside it")
	check(not DigRules.would_bury(Vector3(4.5, 3, 7.5), block), "on top, after a jump")
	check(not DigRules.would_bury(Vector3(4.5, 0, 7.5), block), "far below")


func test_dug_grass_is_bare() -> void:
	var column: Vector2i = _column(IslandGenerator.Surface.GRASS)
	_do(DIG, column)
	var chunk: Vector2i = TerrainData.chunk_at(column.x, column.y)
	var shape: ChunkGeometry = ChunkMesher.build(land, chunk)
	var points: PackedVector3Array = shape.arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = shape.arrays[Mesh.ARRAY_COLOR]
	var corner: Vector2i = column - chunk * TerrainData.CHUNK
	# Blocks around the hole share its corners, so look for the whole top.
	var at: int = 0
	var first: Vector3 = Vector3(corner.x, land.height(column.x, column.y), corner.y)
	while points[at] != first + ChunkMesher.TOP[0] or points[at + 2] != first + ChunkMesher.TOP[2]:
		at += 4
	check(colors[at].r > colors[at].g, "brown, not green: %s" % colors[at])


func test_a_copy_stays_as_it_was() -> void:
	var column: Vector2i = _column(IslandGenerator.Surface.GRASS)
	_do(DIG, column)
	var copy: TerrainData = land.copy()
	_do(DIG, column)
	equal(copy.height(column.x, column.y), land.height(column.x, column.y) + 1, "height")
	equal(copy.changes().size(), 1, "changes")


## The most a late joiner is sent at once.
func test_all_changes_fit_in_one_message() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 5
	var changes: Dictionary[Vector2i, Vector2i] = {
		Vector2i(-2000000, 1999999): Vector2i(-20, 2), Vector2i(-1, -1): Vector2i(300, 0), Vector2i(31, 32): Vector2i(-300, 1)}
	while changes.size() < 5000:
		changes[Vector2i(random.randi_range(-60, 60), random.randi_range(-60, 60))] = Vector2i(random.randi_range(-8, 20), random.randi_range(0, 2))
	var bytes: PackedByteArray = LandCodec.pack(changes)
	equal(LandCodec.unpack(bytes), changes, "the same after the trip")
	check(bytes.size() < 25000, "5,000 columns take %d bytes" % bytes.size())
	print("  5,000 scattered columns take %d bytes" % bytes.size())
	equal(LandCodec.unpack(LandCodec.pack({})).size(), 0, "nothing")
	equal(LandCodec.unpack(PackedByteArray([1, 2, 3])).size(), 0, "not a message")


## Dig a canal and sail into your own base. Seed 1's beach is within reach of a shovel all the way.
func test_a_sloop_sails_up_a_dug_canal() -> void:
	var world: World = World.new(SEED)
	land = world.terrain
	rules = DigRules.new(land, world.dock_transform())
	pack = Storage.new(400)
	var ship: Ship = Ship.new()
	ship.setup(1, ShipLayout.load_file("res://ships/sloop_layout.json"))
	add_child(ship)
	var blocked: Callable = world.is_blocked.bind(ship.layout.draft)
	var dock: Transform3D = world.dock_transform()
	# Straight in from the sea, past the harbor.
	var side: float = IslandGenerator.HARBOR_SIDE + 8.0
	var out: Vector3 = dock * Vector3(side, 0, -26)
	var end: Vector3 = dock * Vector3(side, 0, 12)
	ship.state.heading = world.berth_heading() + PI
	ship.state.position = Vector2(out.x, out.z)
	ship.state.sail = 1.0
	check(_sail(ship, blocked, 20.0), "runs aground on the beach at first")
	var dug: int = 0
	var bottom: int = -ceili(ship.layout.draft)
	var canal: Array[Vector2i] = []
	for along: int in range(0, 80):
		for across: int in range(-10, 11):
			var spot: Vector3 = dock * Vector3(side + across * 0.5, 0, -26 + along * 0.5)
			var column: Vector2i = Vector2i(floori(spot.x), floori(spot.z))
			if not column in canal:
				canal.append(column)
	for column: Vector2i in canal:
		while land.height(column.x, column.y) > bottom:
			var why: String = _do(DIG, column)
			dug += 1
			if why != "":
				check(false, "%s at %s" % [why, column])
				break
	check(dug > 100, "there was land in the way: %d blocks" % dug)
	ship.state.position = Vector2(out.x, out.z)
	ship.state.speed = 0.0
	ship.state.aground = false
	check(not _sail(ship, blocked, 20.0, Vector2(end.x, end.z)), "sails in without touching")
	check(ship.state.position.distance_to(Vector2(end.x, end.z)) < 8.0, "all the way: %s" % [ship.state.position - Vector2(end.x, end.z)])
	check(not blocked.call(ship.state.position), "afloat")
	var under: Vector2i = Vector2i(ship.state.position.floor())
	equal(_do(RAISE, under), "", "fill in one block")
	check(blocked.call(ship.state.position), "and it's in the way again")
	ship.free()
	world.free()


## Runs the ship's own rules. Returns whether it ran aground before the time was up or it got there.
func _sail(ship: Ship, blocked: Callable, seconds: float, goal: Vector2 = Vector2.INF) -> bool:
	for step: int in roundi(seconds * 60.0):
		ship.simulate(1.0 / 60.0, step / 60.0, blocked, 1.0)
		if ship.state.aground:
			return true
		if ship.state.position.distance_to(goal) < 7.0:
			return false
	return false


## Every kind of island, near and far: each surface can be dug to the bottom and filled in again.
func test_every_kind_of_island_can_be_dug() -> void:
	pack = Storage.new(100)
	var kinds: Dictionary[StringName, bool] = {}
	var surfaces: Dictionary[int, bool] = {}
	for island: Island in land.generator.map.islands:
		if kinds.has(island.kind.id):
			continue
		kinds[island.kind.id] = true
		var seen: Dictionary[int, bool] = {}
		for step: int in 400:
			var spot: Vector2 = island.center + Vector2.from_angle(step * 2.4) * island.radius * sqrt(step / 400.0)
			var column: Vector2i = Vector2i(spot.floor())
			var surface: int = land.surface(column.x, column.y)
			if seen.has(surface) or _plan(DIG, column).refusal != "":
				continue
			seen[surface] = true
			surfaces[surface] = true
			for i: int in 16:
				equal(_do(DIG if i < 8 else RAISE, column), "", "block %d of %s on %s" % [i, DigRules._name(surface), island.kind.id])
	equal(kinds.size(), IslandCatalog.main().kinds.size(), "all kinds")
	equal(surfaces.size(), IslandGenerator.Surface.size(), "all surfaces")
	check(land.changes().is_empty() and pack.slots.all(func(s: ItemStack) -> bool: return s == null), "all put back")
