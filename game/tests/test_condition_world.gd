extends NetTestCase
## Conditions shared between whole games in one process, on flat ground.

const REAL_TIME := true
const SHARDS := 2


func _init() -> void:
	port = 30000 + 50 * int(Options.number("shard"))


func after_each() -> void:
	await super.after_each()
	await wait(0.1)


func _join(client: int) -> Game:
	var game: Game = Game.new()
	game.start_aboard = true
	add_game_branch(game)
	if client == 0:
		game.net.host(Transport.direct_host(port), "Host")
	else:
		game.net.join(Transport.direct_client("127.0.0.1", port), "Client%d" % client)
	check(await until(func() -> bool: return game.player != null and game.items.pack() != null, 5.0), "arrived")
	await wait(0.3)
	return game


func _level(game: Game, player: Game, id: StringName) -> int:
	return game.conditions.of(player.net.my_id()).level(id, game.conditions.now())


func _slot(game: Game, kind: StringName) -> int:
	return game.items.pack().slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.kind == kind)


func test_drinking_is_seen_by_everyone_and_by_latecomers() -> void:
	var host: Game = await _join(0)
	var client: Game = await _join(1)
	client.items.use(_slot(client, &"rum"))
	await wait(0.4)
	equal(client.items.pack().total(&"rum"), 0, "the bottle is gone")
	var late: Game = await _join(2)
	for game: Game in [host, client, late]:
		equal(_level(game, client, &"drunk"), 1, "the drinker")
		equal(_level(game, host, &"drunk"), 0, "nobody else")
	for game: Game in [host, late]:
		check(game.remotes[client.net.my_id()].visual.has_node("RumBubbles"), "others see it")
		check(not game.remotes[client.net.my_id()].visual.has_node("Drips"), "and nothing else")
	check(client.player.stagger > 0.0 and client.player.motor.spring > 1.0, "they feel it")
	near(host.player.stagger, 0.0, 0.001, "the host walks straight")
	client.items.use(_slot(client, &"coconut"))
	await wait(0.4)
	equal(_level(host, client, &"drunk"), 0, "lunch helped")


func test_swimming_makes_you_wet_and_sober() -> void:
	var host: Game = await _join(0)
	var client: Game = await _join(1)
	client.items.use(_slot(client, &"rum"))
	await wait(0.4)
	client.player.place(Transform3D(Basis.IDENTITY, Vector3(300, -1, 300)))
	client.player.frozen = false
	await wait(0.8)
	for game: Game in [host, client]:
		equal([_level(game, client, &"wet"), _level(game, client, &"drunk")], [1, 0], "wet and sober")
	check(client.player.visual.has_node("Drips") and not client.player.visual.has_node("RumBubbles"), "and it shows")
	check(client.player.motor.pace < 1.0, "heavy boots")


func test_what_has_no_use_stays() -> void:
	var host: Game = await _join(0)
	host.player.board(host.ships[Game.SLOOP], host.ships[Game.SLOOP].layout.points[&"hatch"])
	host.items.send(Game.SLOOP, host.items.hold(Game.SLOOP).slots.find_custom(
			func(s: ItemStack) -> bool: return s != null and s.kind == &"stone"), ItemWorld.BACKPACK)
	await wait(0.2)
	host.items.use(_slot(host, &"stone"))
	host.items._use.rpc_id(1, _slot(host, &"stone"), &"stone")
	await wait(0.2)
	equal(host.items.pack().total(&"stone"), 12, "nobody eats stones")
