extends NetTestCase
## Whole games talking to each other in one process, on flat ground.

const REAL_TIME := true
const SHARDS := 5

var host: Game


func _init() -> void:
	port = 28700 + 50 * int(Options.number("shard"))


func after_each() -> void:
	await super.after_each()
	await wait(0.1)


## NetTestCase expects a branch with a node called Net, which every Game has.
func _game(aboard: bool) -> Game:
	var game: Game = Game.new()
	game.start_aboard = aboard
	add_game_branch(game)
	return game


func _start(clients: int, aboard: bool = true) -> Array[Game]:
	host = _game(aboard)
	host.net.host(Transport.direct_host(port), "Host")
	var games: Array[Game] = [host]
	for i: int in clients:
		games.append(_join(aboard, "Client%d" % i))
	for game: Game in games:
		check(await until(func() -> bool: return game.player != null, 5.0), "%s started" % game.net.my_id())
	return games


func _join(aboard: bool, title: String) -> Game:
	var game: Game = _game(aboard)
	game.net.join(Transport.direct_client("127.0.0.1", port), title)
	return game


func _stand_at(game: Game, point: StringName) -> void:
	game.player.board(game.ships[1], game.ships[1].layout.points[point])
	await wait(0.4)


func test_everyone_sees_everyone() -> void:
	var games: Array[Game] = await _start(2)
	await wait(0.5)
	for game: Game in games:
		equal(game.remotes.size(), 2, "sees two others")
		for remote: RemotePlayer in game.remotes.values():
			check(remote.visible and remote.latest != null, "they're drawn")


func test_client_takes_wheel_sets_sail_and_steers() -> void:
	var games: Array[Game] = await _start(1)
	var client: Game = games[1]
	await _stand_at(client, &"anchor")
	equal(client.interaction.prompt, "Raise the anchor", "prompt")
	client.use()
	await _stand_at(client, &"sail")
	client.use()
	await wait(0.6)
	check(not host.ships[1].state.anchored, "anchor is up")
	check(host.ships[1].state.sail > 0.1, "sail is going up")
	await _stand_at(client, &"wheel")
	client.use()
	client.player.read_input = func() -> MoveInput:
		var input: MoveInput = MoveInput.new()
		input.direction.x = 1.0
		return input
	await wait(1.2)
	equal(host.ships[1].state.wheel_holder, client.net.my_id(), "client holds the wheel")
	near(host.ships[1].state.rudder, 1.0, 0.01, "rudder goes right")
	check(client.player.is_steering(), "client knows it")
	check(client.player.motor.deck_position().distance_to(client.ships[1].layout.points[&"wheel"]) < 0.05, "stays at the wheel")


func _sail_away() -> void:
	host.ships[1].state.position = Vector2(300, -100)
	host.ships[1].state.speed = 10.0
	host.controls[1]._sail_setting = 2
	host.ships[1].state.sail = 1.0
	host.ships[1].state.anchored = false


func test_client_ship_matches_the_host() -> void:
	var games: Array[Game] = await _start(1)
	var client: Game = games[1]
	_sail_away()
	await wait(1.5)
	for i: int in 30:
		await get_tree().process_frame
		var shown: Ship = client.ships[1]
		var lag: float = host.clock.now() - client.clock.render_time()
		var truth: Vector2 = host.ships[1].state.position - host.ships[1].state.forward() * 10.0 * lag
		var off: float = truth.distance_to(shown.state.position)
		check(off < 0.3, "off by %f m" % off)


func test_still_players_stay_put_on_every_screen() -> void:
	var games: Array[Game] = await _start(2)
	_sail_away()
	host.ships[1].state.steer = 1.0
	await wait(1.0)
	var first: Dictionary[String, Vector3] = {}
	var worst: Dictionary[String, float] = {}
	for game: Game in games:
		game.drawn.connect(func() -> void:
			for id: int in game.remotes:
				var at: Vector3 = game.ships[1].pose().affine_inverse() * game.remotes[id].position
				var key: String = "%d sees %d" % [game.net.my_id(), id]
				first.get_or_add(key, at)
				worst[key] = maxf(worst.get(key, 0.0), at.distance_to(first[key])))
	await wait(1.5)
	equal(worst.size(), 6, "all were watched")
	for key: String in worst:
		check(worst[key] < 0.02, "%s drift %f" % [key, worst[key]])


func test_joining_aboard_at_full_speed() -> void:
	await _start(0, false)
	_sail_away()
	host.player.board(host.ships[1], Vector3(0, 1.5, 1.0))
	await wait(0.5)
	var late: Game = _join(true, "Late")
	check(await until(func() -> bool: return late.player != null, 5.0), "started")
	await wait(3.0)
	equal(late.player.motor.mode, PlayerMotor.Mode.ABOARD, "on deck")
	near(late.player.motor.deck_position().y, 1.5, 0.05, "standing on it")


func test_wheel_frees_when_the_holder_vanishes() -> void:
	var games: Array[Game] = await _start(1)
	var client: Game = games[1]
	await _stand_at(client, &"wheel")
	client.use()
	client.player.read_input = func() -> MoveInput:
		var input: MoveInput = MoveInput.new()
		input.direction.x = -1.0
		return input
	await wait(1.2)
	check(host.ships[1].state.wheel_holder != 0, "held")
	client.net.muted = true
	client.process_mode = Node.PROCESS_MODE_DISABLED
	check(await until(func() -> bool: return host.ships[1].state.wheel_holder == 0, 6.0), "freed within 6 s")
	check(await until(func() -> bool: return is_zero_approx(host.ships[1].state.rudder), 2.0), "rudder centers")
	equal(host.remotes.size(), 0, "their pirate is gone")


func test_nobody_can_move_someone_else() -> void:
	var games: Array[Game] = await _start(2)
	await wait(0.3)
	var victim: int = games[2].net.my_id()
	var forged: PlayerState = PlayerState.new()
	forged.id = victim
	forged.time = host.clock.now() + 100.0
	forged.position = Vector3(999, 0, 0)
	games[1]._receive_player.rpc_id(1, StateCodec.pack([forged], []))
	await wait(0.3)
	check(host.remotes[victim].latest.position.x < 900.0, "ignored")


func test_bell_brings_back_an_empty_ship() -> void:
	await _start(0, false)
	host.ships[1].state.position = Vector2(300, -100)
	host.player.place(Transform3D(Basis.IDENTITY, host.ground.bell_position() + Vector3(-1, 0.1, 0)))
	await wait(0.3)
	equal(host.interaction.kind, &"bell", "in reach")
	host.use()
	await wait(0.2)
	check(host.ships[1].state.position.distance_to(host.ground.berth_position(5.0)) < 0.5, "back at the dock")


func test_players_in_two_places_at_once() -> void:
	var games: Array[Game] = await _start(1, false)
	var client: Game = games[1]
	client.player.place(Transform3D(Basis.IDENTITY, Vector3(0, 2.1, -400)))
	client.player.read_input = func() -> MoveInput:
		var input: MoveInput = MoveInput.new()
		input.direction.y = -1.0
		return input
	await wait(1.0)
	equal(client.player.motor.mode, PlayerMotor.Mode.LAND, "walking on the far island")
	equal(host.player.motor.mode, PlayerMotor.Mode.LAND, "host still at home")
	check(host.remotes[client.net.my_id()].position.z < -401.0, "host sees them walk there")


func test_leaving_and_hosting_again() -> void:
	var games: Array[Game] = await _start(1)
	games[1].net.leave()
	await wait(0.2)
	check(games[1].player == null and games[1].ships.is_empty() and games[1].remotes.is_empty(), "all cleared")
	port += 1
	games[1].net.host(Transport.direct_host(port), "Again")
	check(await until(func() -> bool: return games[1].player != null, 3.0), "can host afterwards")


func test_steps_run_in_a_bunch_are_stamped_as_evenly_as_they_move() -> void:
	await _start(0)
	await wait(0.3)
	var before: float = host.ships[1].state.time
	for i: int in 3:
		host._physics_process(1.0 / 60.0)
	near(host.ships[1].state.time - before, 0.05, 0.006, "ship time for three steps")


func test_a_ship_stamped_slightly_ahead_is_drawn_where_it_was() -> void:
	await _start(0)
	_sail_away()
	var ship: Ship = host.ships[1]
	ship.state.time = 100.0
	ship.update_pose(100.0)
	var there: Vector3 = ship.pose().origin
	ship.update_pose(99.98)
	near(Vector2(there.x, there.z).distance_to(Vector2(ship.pose().origin.x, ship.pose().origin.z)), 0.2, 0.01, "distance")
