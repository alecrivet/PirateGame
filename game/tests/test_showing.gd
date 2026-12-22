extends GameTestCase
## Pointing and emotes between whole games talking to each other in one process, on flat ground.

const REAL_TIME := true
const SHARDS := 3
const SHIP := Game.SLOOP


func _init() -> void:
	port = 31300 + 50 * int(Options.number("shard"))


## Everyone has landed on their feet before the first test step.
func _start(clients: int, aboard: bool = true) -> Array[Game]:
	var games: Array[Game] = await super._start(clients, aboard)
	check(await until(func() -> bool: return games.all(func(g: Game) -> bool: return g.player.motor.is_on_floor()), 3.0), "on their feet")
	await wait(0.2)
	return games


func _aim(game: Game, at: Vector3) -> void:
	var way: Vector3 = (at - (game.player.motor.world_position() + Vector3.UP * CameraRig.HEAD)).normalized()
	game.player.camera.yaw = atan2(-way.x, -way.z) + (game.player.motor.ship.state.heading if game.player.motor.ship != null else 0.0)
	game.player.camera.pitch = asin(way.y)
	await wait(0.1)


func _marker(game: Game, player: Game) -> Marker:
	return game.markers.all.get(StringName("point/%d" % player.net.my_id()))


func _arm(game: Game, player: Game) -> float:
	return game.visual_of(player.net.my_id())._arm_right.rotation.x


func test_everyone_sees_where_a_friend_points() -> void:
	var games: Array[Game] = await _start(2, false)
	var bell: Vector3 = host.ground.bell_position() + Vector3.UP * 1.6
	games[1].player.place(Transform3D(Basis.IDENTITY, host.ground.bell_position() + Vector3(-1.0, 0.1, 6.0)))
	await wait(0.3)
	await _aim(games[1], bell)
	games[1].pointing.point()
	await wait(0.4)
	for game: Game in games:
		var marker: Marker = _marker(game, games[1])
		check(marker != null, "%s sees a marker" % game.net.my_id())
		if marker != null:
			equal([marker.title, marker.by], ["Bell!", "Client0"], "what, and from whom")
			check(marker.world().distance_to(bell) < 1.0, "at the bell")
		check(_arm(game, games[1]) > 1.0, "and an arm that points")
	var late: Game = _join(false, "Late")
	check(await until(func() -> bool: return late.player != null, 5.0), "someone joins")
	await wait(0.3)
	equal(late.markers.all.size(), 0, "an old marker isn't news to them")
	Tuning.override("pointing.marker_seconds", 0.2)
	games[2].pointing.point()
	await wait(0.6)
	equal(_marker(host, games[2]), null, "markers go away by themselves")
	Tuning.reload()


func test_friends_ships_and_rum_say_their_own_names() -> void:
	var games: Array[Game] = await _start(1, false)
	var feet: Vector3 = host.player.motor.world_position()
	games[1].player.place(Transform3D(Basis.IDENTITY, feet + Vector3(0, 0, -5)))
	await wait(0.5)
	await _aim(host, feet + Vector3(0, 0.9, -5))
	equal(host.pointing.seen().title, "Client0", "a friend")
	await _aim(host, host.ships[SHIP].pose().origin + Vector3.UP * 2.0)
	equal(host.pointing.seen().title, host.ships[SHIP].layout.title, "a ship")
	equal(host.pointing.seen().ship, host.ships[SHIP], "and the marker goes along with it")
	host.items._add_drop.rpc(900, ItemStack.new(&"rum", 1).to_data(), feet + Vector3(2.5, 0, 2), -1, false)
	await _aim(host, host.items.drops[900].position)
	equal(host.pointing.seen().title, ItemCatalog.kind(&"rum").title, "a bottle")
	await _aim(host, feet + Vector3(0, 60, -5))
	equal(host.pointing.seen().title, Pointing.NOTHING_THERE, "the sky")


func test_a_marker_on_a_ship_sails_along() -> void:
	var games: Array[Game] = await _start(1)
	var spot: Vector3 = host.ships[SHIP].layout.points[&"wheel"]
	games[1].player.board(games[1].ships[SHIP], Vector3(0.0, 1.5, -2.0))
	await wait(0.2)
	await _aim(games[1], games[1].ships[SHIP].pose() * (spot + Vector3(1.5, 0.0, -1.0)))
	games[1].pointing.point()
	await wait(0.3)
	var before: Vector3 = _marker(host, games[1]).world()
	var on_deck: Vector3 = host.ships[SHIP].pose().affine_inverse() * before
	check(on_deck.y > 1.0 and absf(on_deck.x) < 3.0 and absf(on_deck.z) < 8.0, "it starts on the deck, at %s" % on_deck)
	_sail_away()
	await wait(1.0)
	for game: Game in games:
		var marker: Marker = _marker(game, games[1])
		equal(marker.ship, game.ships[SHIP], "on the ship")
		check(marker.world().distance_to(before) > 50.0, "went along")
		check((game.ships[SHIP].pose().affine_inverse() * marker.world()).distance_to(on_deck) < 0.1, "still at the same spot on deck")


func test_nobody_far_away_is_bothered() -> void:
	var games: Array[Game] = await _start(1, false)
	games[1].player.place(Transform3D(Basis.IDENTITY, Vector3(0, 2.1, -400)))
	await wait(0.4)
	host.pointing.point()
	await wait(0.3)
	check(_marker(host, host) != null, "the pointer sees it")
	equal(_marker(games[1], host), null, "360 m away, nobody does")


func test_dancing_is_seen_by_everyone_and_by_latecomers() -> void:
	var games: Array[Game] = await _start(1)
	games[1].emotes.start(&"dance")
	await wait(0.3)
	var late: Game = _join(true, "Late")
	check(await until(func() -> bool: return late.player != null, 5.0), "someone joins")
	await wait(0.4)
	for game: Game in [host, games[1], late]:
		equal(game.emotes.staying(games[1].net.my_id()), &"dance", "%s sees it" % game.net.my_id())
		check(game.visual_of(games[1].net.my_id()).pose.has(&"whole"), "and it's drawn")
		equal(game.emotes.staying(1), &"", "nobody else dances")
	host.emotes.start(&"dance")
	await wait(0.3)
	var arms: Array = [1, games[1].net.my_id()].map(func(id: int) -> float: return late.visual_of(id).pose[&"arm_left"].z)
	near(arms[0], arms[1], 0.5, "two dancers are in step")
	games[1].player.read_input = func() -> MoveInput:
		var input: MoveInput = MoveInput.new()
		input.direction = Vector2(0, 1)
		return input
	await wait(0.5)
	for game: Game in [host, games[1], late]:
		equal(game.emotes.staying(games[1].net.my_id()), &"", "walking off ends it")
		equal(game.emotes.staying(1), &"dance", "only for them")


func test_a_wave_is_over_in_a_moment() -> void:
	var games: Array[Game] = await _start(1)
	games[1].emotes.start(&"sit")
	await wait(0.3)
	games[1].emotes.start(&"wave")
	await wait(0.3)
	for game: Game in games:
		equal([game.emotes.doing(games[1].net.my_id()), game.emotes.staying(games[1].net.my_id())], [&"wave", &"sit"], "waves sitting down")
	var late: Game = _join(true, "Late")
	check(await until(func() -> bool: return late.player != null, 5.0), "someone joins")
	await wait(0.2)
	equal(late.emotes.doing(games[1].net.my_id()), &"", "too late for the wave")
	await wait(EmoteCatalog.kind(&"wave").seconds)
	equal(host.emotes.doing(games[1].net.my_id()), &"", "over by itself")
	equal(late.emotes.staying(games[1].net.my_id()), &"sit", "still sitting")


func test_hands_full_or_switched_off() -> void:
	var games: Array[Game] = await _start(1)
	host.emotes._start.rpc_id(1, &"no_such_emote")
	games[1].emotes.start(&"sit")
	await wait(0.3)
	host.rules.switch(&"emotes", false)
	host.rules.switch(&"pointing", false)
	await wait(0.4)
	for game: Game in games:
		equal(game.emotes.staying(games[1].net.my_id()), &"", "gets up when it's switched off")
	games[1].emotes._start.rpc_id(1, &"sit")
	games[1].pointing.point()
	games[1].pointing._ask.rpc_id(1, "Cheat", Vector3.ZERO, -1)
	await wait(0.3)
	equal([host.emotes.staying(games[1].net.my_id()), host.markers.all.size()], [&"", 0], "the host refuses")
	host.rules.back_to_usual()
	await wait(0.2)
	host.player.board(host.ships[SHIP], host.ships[SHIP].layout.points[&"wheel"])
	await wait(0.2)
	host.use()
	check(await until(func() -> bool: return host.player.is_steering(), 2.0), "at the wheel")
	host.emotes.start(&"dance")
	await wait(0.2)
	equal(host.emotes.staying(1), &"", "no dancing at the wheel")
