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
