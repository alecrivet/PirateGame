extends GameTestCase
## Arriving in a game that's already going, and what's left behind after leaving one.

const REAL_TIME := true
const SHARDS := 3


func _init() -> void:
	port = 30200 + 50 * int(Options.number("shard"))


func test_a_late_joiner_gets_the_time_the_ship_and_the_roster() -> void:
	await _start(1, false)
	_sail_away()
	await wait(1.5)
	var late: Game = _join(false, "  Late \n Larry  ")
	check(await until(func() -> bool: return late.player != null, 5.0), "started")
	await wait(1.0)
	near(late.clock.now(), host.clock.now(), 0.05, "the same time")
	var names: Array = late.net.players.values().map(func(p: PlayerInfo) -> String: return p.name)
	names.sort()
	equal(names, ["Client0", "Host", "Late Larry"], "everyone, with tidy names")
	await late.drawn
	var behind: float = host.ships[1].state.time - late.clock.render_time()
	var truth: Vector2 = host.ships[1].state.position - host.ships[1].state.forward() * host.ships[1].state.speed * behind
	near(truth.distance_to(late.ships[1].state.position), 0.0, 0.5, "the ship is where the host has it")


func test_starting_aboard_at_full_speed() -> void:
	await _start(0, false)
	_sail_away()
	host.player.board(host.ships[1], Vector3(0, 1.5, 1.0))
	await wait(0.5)
	var late: Game = _join(true, "Late")
	check(await until(func() -> bool: return late.player != null, 5.0), "started")
	await wait(5.0)
	equal(late.player.motor.mode, PlayerMotor.Mode.ABOARD, "on deck")
	near(late.player.motor.deck_position().y, 1.5, 0.05, "standing on it")
	check(host.ships[1].state.speed > 5.0, "still sailing")


func test_starting_on_the_dock() -> void:
	await _start(0, false)
	_sail_away()
	var late: Game = _join(false, "Late")
	check(await until(func() -> bool: return late.player != null, 5.0), "started")
	await wait(1.0)
	equal(late.player.motor.mode, PlayerMotor.Mode.LAND, "ashore")
	check(late.player.motor.world_position().distance_to(late.ground.dock_spawn().origin) < 0.2, "on the dock")


## Friends on bad connections come and go at any moment, also halfway through joining.
func test_twenty_quick_joins_and_leaves_leave_nobody_behind() -> void:
	await _start(0, false)
	for i: int in 20:
		var visitor: Game = _join(i % 2 == 0, "Visitor%d" % i)
		await wait(0.03 * (i % 10))
		visitor.net.leave()
	check(await until(func() -> bool: return host.net.players.size() == 1 and host.net._expected.is_empty(), 8.0),
			"only the host is left, not %d players and %d on their way" % [host.net.players.size(), host.net._expected.size()])
	equal(host.remotes.size(), 0, "no extra pirates")
	var last: Game = _join(true, "Last")
	check(await until(func() -> bool: return last.player != null, 5.0), "there's still room")
	equal(host.net.players.size(), 2, "just the two")


func test_falling_out_of_the_world_while_aboard() -> void:
	var games: Array[Game] = await _start(1)
	_sail_away()
	await wait(0.5)
	for game: Game in games:
		game.player.motor.position.y -= 200.0
	await wait(1.0)
	for game: Game in games:
		check(game.player.motor.ship == game.ships[1], "back on their ship")
		near(game.player.motor.deck_position().y, 1.5, 0.05, "on deck")
