extends NetTestCase
## Conditions shared between whole games in one process, on flat ground.

const REAL_TIME := true
const SHARDS := 2


func _init() -> void:
	port = 30000 + 50 * int(Options.number("shard"))


func after_each() -> void:
	await super.after_each()
	Tuning.reload()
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
	return game.conditions.of(player.net.my_id()).level(id)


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
	for game: Game in [host, client, late]:
		equal([_level(game, client, &"drunk"), _level(game, client, &"fed")], [1, 1], "lunch settles it")
	Tuning.override("matter.digesting_speed", 100.0)
	# A friend may still be humming along, so let feelings fade too.
	Tuning.override("matter.calming_speed", 100.0)
	await wait(0.6)
	for game: Game in [host, client, late]:
		equal(game.conditions.of(client.net.my_id()).current(), [] as Array[StringName], "sober and hungry")


func test_swimming_makes_you_wet_and_sobers_you_faster() -> void:
	var host: Game = await _join(0)
	var client: Game = await _join(1)
	client.items.use(_slot(client, &"rum"))
	await wait(0.4)
	client.player.place(Transform3D(Basis.IDENTITY, Vector3(300, -1, 300)))
	client.player.frozen = false
	await wait(0.8)
	for game: Game in [host, client]:
		equal([_level(game, client, &"wet"), _level(game, client, &"drunk")], [1, 1], "wet, and drunk for now")
	check(client.player.visual.has_node("Drips") and client.player.visual.has_node("RumBubbles"), "and both show")
	check(host.conditions.of(client.net.my_id()).stat(&"digest") > 1.0, "a cold sea clears the head")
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


func test_a_good_mood_is_catching_nearby() -> void:
	var host: Game = await _join(0)
	var client: Game = await _join(1)
	host.conditions.pour(ConditionWorld.player(1), &"inside", {&"rum": 1.0})
	await wait(0.8)
	for game: Game in [host, client]:
		equal([_level(game, client, &"merry") > 0, _level(game, client, &"drunk"), _level(game, host, &"merry")],
				[true, 0, 0], "a friend cheers up, and nobody else drank")
	client.player.place(Transform3D(Basis.IDENTITY, Vector3(300, -1, 300)))
	client.player.frozen = false
	Tuning.override("matter.calming_speed", 100.0)
	await wait(1.0)
	equal([_level(host, client, &"merry"), _level(client, client, &"merry")], [0, 0], "not from far away")


func test_anything_can_take_part() -> void:
	var host: Game = await _join(0)
	var client: Game = await _join(1)
	host.conditions.add(&"statue/1", &"pirate", func() -> Vector3: return host.player.motor.world_position())
	host.conditions.pour(ConditionWorld.player(1), &"inside", {&"rum": 1.0})
	await wait(0.8)
	for game: Game in [host, client]:
		check(game.conditions.on_thing(&"statue/1").level(&"merry") > 0, "it catches the mood like anyone")
	host.conditions.remove(&"statue/1")
	await wait(0.4)
	equal(client.conditions.on_thing(&"statue/1").current(), [] as Array[StringName], "gone for everyone")
