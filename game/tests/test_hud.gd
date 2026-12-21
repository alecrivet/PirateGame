extends NetTestCase
## The words on screen during a real game.

const REAL_TIME := true


func _init() -> void:
	port = 29600


func test_names_the_biome_the_player_is_in() -> void:
	var game: Game = Game.new()
	var world: World = World.new()
	game.ground.sea = world.sea
	add_game_branch(game)
	var hud: Hud = Hud.new()
	hud.game = game
	add_child(hud)
	game.net.host(Transport.direct_host(port), "Host")
	check(await until(func() -> bool: return game.player != null, 5.0), "started")
	# This game's own dock is somewhere else than the one the sea keeps clear of.
	game.player.place(world.dock_spawn())
	await until(func() -> bool: return hud._sea_title.text == "", 1.0)
	for frame: int in 3:
		await get_tree().process_frame
	equal(hud._sea_title.text, "", "on the dock")
	var biome: SeaBiome = world.sea.biomes()[0]
	var at: Vector2 = Vector2.ZERO
	while world.sea.amount(biome.id, at) < 1.0:
		at.x += 1.0
	game.player.place(Transform3D(Basis.IDENTITY, Vector3(at.x, 0.0, at.y)))
	check(await until(func() -> bool: return biome.title in hud._sea_title.text, 1.0), "shows \"%s\"" % biome.title)
	hud.queue_free()
	world.free()


func test_says_nothing_about_the_sea_on_land() -> void:
	var game: Game = Game.new(World.new())
	add_game_branch(game)
	var hud: Hud = Hud.new()
	hud.game = game
	add_child(hud)
	game.net.host(Transport.direct_host(port + 1), "Host")
	check(await until(func() -> bool: return game.player != null and not game.player.frozen, 10.0), "started")
	var land: IslandGenerator = (game.ground as World).terrain.generator
	var goo: SeaBiome = game.ground.sea.biomes()[0]
	for island: Island in land.map.islands:
		var column: Vector2i = Vector2i(island.center)
		if game.ground.sea.amount(goo.id, island.center) == 1.0 and land.height(column.x, column.y) > 2:
			game.player.motor.place(Vector3(column.x + 0.5, land.height(column.x, column.y), column.y + 0.5))
			break
	await get_tree().process_frame
	equal(hud._sea_title_text(0.1), "", "inland, on an island in the middle of it")
	hud.queue_free()
