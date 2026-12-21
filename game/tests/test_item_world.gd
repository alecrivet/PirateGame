extends NetTestCase
## Items shared between whole games talking to each other in one process, on flat ground.

const REAL_TIME := true
const SHARDS := 5
const PACK := ItemWorld.BACKPACK
const HOLD := Game.SLOOP

var host: Game


func _init() -> void:
	port = 29200 + 50 * int(Options.number("shard"))


func after_each() -> void:
	await super.after_each()
	await wait(0.1)


func _start(clients: int, aboard: bool) -> Array[Game]:
	host = _game(aboard)
	host.net.host(Transport.direct_host(port), "Host")
	var games: Array[Game] = [host]
	for i: int in clients:
		games.append(_join(aboard, "Client%d" % i))
	for game: Game in games:
		await _arrived(game)
	return games


func _game(aboard: bool) -> Game:
	var game: Game = Game.new()
	game.start_aboard = aboard
	add_game_branch(game)
	return game


func _join(aboard: bool, title: String) -> Game:
	var game: Game = _game(aboard)
	game.net.join(Transport.direct_client("127.0.0.1", port), title)
	return game


func _arrived(game: Game) -> void:
	check(await until(func() -> bool: return game.player != null and game.items.pack() != null, 5.0), "arrived")
	await wait(0.3)


func _stand_at_hatch(game: Game) -> void:
	game.player.board(game.ships[HOLD], game.ships[HOLD].layout.points[&"hatch"])
	await wait(0.4)


func _find(storage: Storage, kind: StringName) -> int:
	for slot: int in storage.slots.size():
		if storage.at(slot) != null and storage.at(slot).kind == kind:
			return slot
	return -1


func _all(kind: StringName) -> int:
	var sum: int = host.items.hold(HOLD).total(kind)
	for pack: Storage in host.items._packs.values():
		sum += pack.total(kind)
	for drop: DroppedItem in host.items.drops.values():
		sum += drop.stack.count if drop.stack.kind == kind else 0
	return sum


func test_everyone_starts_with_something_and_sees_the_hold() -> void:
	var games: Array[Game] = await _start(1, true)
	for game: Game in games:
		check(game.items.pack().total(&"rum") == 1, "a bottle of their own")
		equal(game.items.hold(HOLD).to_data(), host.items.hold(HOLD).to_data(), "the same hold")
	equal(games[1].items._packs.size(), 1, "a client knows only its own backpack")


func test_sharing_through_the_hold() -> void:
	var games: Array[Game] = await _start(1, true)
	var client: Game = games[1]
	await _stand_at_hatch(client)
	equal(client.interaction.prompt, "Open the hold", "prompt")
	var opened: Array[int] = []
	client.items.hold_opened.connect(func(id: int) -> void: opened.append(id))
	client.use()
	equal(opened, [HOLD] as Array[int], "opens it")
	client.items.send(HOLD, _find(client.items.hold(HOLD), &"hide"), PACK)
	client.items.send(PACK, _find(client.items.pack(), &"coconut"), HOLD)
	await wait(0.4)
	equal(client.items.pack().total(&"hide"), 6, "taken")
	for game: Game in games:
		equal([game.items.hold(HOLD).total(&"hide"), game.items.hold(HOLD).total(&"coconut")], [0, 2], "everyone sees it")


## The hatch lies right in front of the wheel, and must not get in the way of it.
func test_the_wheel_can_be_taken_from_the_front() -> void:
	await _start(0, true)
	host.player.board(host.ships[HOLD], host.ships[HOLD].layout.points[&"hatch"])
	host.player.read_input = func() -> MoveInput:
		var input: MoveInput = MoveInput.new()
		input.direction.y = 1.0
		return input
	await wait(1.5)
	equal(host.interaction.prompt, "Take the wheel", "prompt, at %s" % host.player.motor.deck_position())


func test_dropping_and_picking_up_on_land() -> void:
	var games: Array[Game] = await _start(1, false)
	var client: Game = games[1]
	client.items.drop(PACK, _find(client.items.pack(), &"coconut"), 1)
	await wait(0.4)
	equal(client.items.pack().total(&"coconut"), 1, "one less")
	for game: Game in games:
		equal(game.items.drops.size(), 1, "everyone sees it")
		var drop: DroppedItem = game.items.drops.values()[0]
		near(drop.position.y, 2.0, 0.05, "lies on the dock")
		check(drop.position.distance_to(client.player.motor.world_position()) < 0.6, "by their feet")
	equal(host.interaction.prompt, "Pick up Coconut", "the host spawned beside it")
	host.use()
	await wait(0.4)
	equal(host.items.pack().total(&"coconut"), 3, "picked up")
	for game: Game in games:
		equal(game.items.drops.size(), 0, "gone everywhere")


func test_two_grab_the_same_thing() -> void:
	var games: Array[Game] = await _start(2, false)
	host.items.drop(PACK, _find(host.items.pack(), &"rum"), 1)
	await wait(0.4)
	var drop_id: int = host.items.drops.keys()[0]
	games.reverse()
	for game: Game in games:
		game.items.pick_up(drop_id)
		game.items.pick_up(drop_id)
	await wait(0.4)
	equal(_all(&"rum"), 9, "still six in the hold and one each")
	equal(host.items.drops.size(), 0, "someone has it")


func test_drops_stay_put_on_a_moving_deck() -> void:
	var games: Array[Game] = await _start(1, true)
	var client: Game = games[1]
	client.items.drop(PACK, _find(client.items.pack(), &"rum"), 1)
	await wait(0.4)
	host.ships[1].state.position = Vector2(300, -100)
	host.ships[1].state.speed = 10.0
	host.controls[1]._sail_setting = 2
	host.ships[1].state.sail = 1.0
	host.ships[1].state.anchored = false
	await wait(1.0)
	for game: Game in games:
		var drop: DroppedItem = game.items.drops.values()[0]
		var local: Vector3 = game.ships[1].pose().affine_inverse() * drop.position
		near(local.y, 1.5, 0.02, "on deck")
		check(local.distance_to(client.player.motor.deck_position()) < 0.6, "still by their feet")
	equal(client.interaction.prompt, "Pick up Rum", "still in reach")


func test_drops_float_at_sea() -> void:
	await _start(0, false)
	host.player.place(Transform3D(Basis.IDENTITY, Vector3(200, -1.2, 0)))
	await wait(1.0)
	equal(host.player.motor.mode, PlayerMotor.Mode.SWIM, "swimming")
	host.items.drop(PACK, _find(host.items.pack(), &"rum"), 1)
	await wait(0.3)
	var drop: DroppedItem = host.items.drops.values()[0]
	check(drop.afloat, "floats")
	near(drop.position.y, WaveField.height(Vector2(drop.position.x, drop.position.z), host.clock.render_time()), 0.2, "on the waves")
	equal(host.interaction.prompt, "Pick up Rum", "a swimmer can reach it")


func test_out_of_reach_is_refused() -> void:
	var games: Array[Game] = await _start(1, false)
	var client: Game = games[1]
	var before: String = JSON.stringify(host.items.hold(HOLD).to_data())
	client.items.send(HOLD, 0, PACK)
	client.items.move(PACK, 0, HOLD, 31, 1)
	client.items.sort(HOLD)
	client.items.drop(HOLD, 0, 5)
	client.items._move.rpc_id(1, PACK, -4, 77, 900, -3, &"rum")
	client.items._drop.rpc_id(1, PACK, 0, -5, &"rum")
	await wait(0.4)
	equal(JSON.stringify(host.items.hold(HOLD).to_data()), before, "not from the dock")
	host.items.drop(PACK, 0, 1)
	await wait(0.3)
	client.player.place(Transform3D(Basis.IDENTITY, Vector3(0, 2.1, 20)))
	await wait(0.4)
	client.items.pick_up(host.items.drops.keys()[0])
	await wait(0.3)
	equal(host.items.drops.size(), 1, "not from far away")


func test_a_late_request_moves_nothing_else() -> void:
	await _start(0, true)
	await _stand_at_hatch(host)
	var slot: int = _find(host.items.hold(HOLD), &"hide")
	host.items._send.rpc_id(1, HOLD, slot, PACK, &"stone")
	await wait(0.2)
	equal(host.items.hold(HOLD).total(&"hide"), 6, "the hide stays, because stone was asked for")


func test_many_people_moving_things_at_once() -> void:
	var games: Array[Game] = await _start(2, true)
	for game: Game in games:
		await _stand_at_hatch(game)
	var before: Dictionary[StringName, int] = {}
	for kind: StringName in ItemCatalog.kinds():
		before[kind] = _all(kind)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 5
	for round_: int in 60:
		for game: Game in games:
			for i: int in 4:
				var from: int = [PACK, HOLD][random.randi_range(0, 1)]
				var to: int = [PACK, HOLD][random.randi_range(0, 1)]
				var slot: int = random.randi_range(0, 12)
				match random.randi_range(0, 6):
					0:
						game.items.send(from, slot, to)
					1:
						game.items.sort(from)
					2:
						game.items.drop(from, slot, random.randi_range(1, 4))
					3:
						if not game.items.drops.is_empty():
							game.items.pick_up(game.items.drops.keys()[random.randi_range(0, game.items.drops.size() - 1)])
					_:
						game.items.move(from, slot, to, random.randi_range(0, 12), random.randi_range(1, 20))
		await get_tree().process_frame
	await wait(0.5)
	for kind: StringName in before:
		equal(_all(kind), before[kind], "total of %s" % kind)
	for game: Game in games:
		var id: int = game.net.my_id()
		equal(game.items.pack().to_data(), host.items._packs[id].to_data(), "%d agrees on its backpack" % id)
		equal(game.items.hold(HOLD).to_data(), host.items.hold(HOLD).to_data(), "%d agrees on the hold" % id)
		equal(game.items.drops.size(), host.items.drops.size(), "%d agrees on what's lying around" % id)


func test_joining_late_and_coming_back() -> void:
	await _start(0, true)
	await _stand_at_hatch(host)
	host.items.send(HOLD, _find(host.items.hold(HOLD), &"club"), PACK)
	host.items.drop(PACK, _find(host.items.pack(), &"rum"), 1)
	await wait(0.2)
	var first: Game = _join(true, "Anne")
	await _arrived(first)
	equal(first.items.hold(HOLD).total(&"club"), 0, "sees the hold as it is")
	equal(first.items.drops.size(), 1, "sees what's on deck")
	check(first.items.drops.values()[0].ship == first.ships[HOLD], "on the right ship")
	first.items.drop(PACK, _find(first.items.pack(), &"coconut"), 2)
	await wait(0.3)
	first.net.leave()
	await wait(0.3)
	check(first.items.drops.is_empty() and first.items.pack() == null, "nothing left over")
	first.net.join(Transport.direct_client("127.0.0.1", port), "Anne")
	await _arrived(first)
	equal([first.items.pack().total(&"rum"), first.items.pack().total(&"coconut")], [1, 0], "her own backpack again, not a new one")


func test_heavy_loads_slow_you_down() -> void:
	await _start(0, false)
	near(host.items.pace(), 1.0, 0.001, "light")
	host.items.pack().add(ItemStack.new(&"stone", 40))
	near(host.items.pace(), 60.0 / host.items.pack().weight(), 0.001, "twice the load, half the pace")
	host.player.place(Transform3D(Basis.IDENTITY, Vector3(0, 2.1, 0)))
	host.player.read_input = func() -> MoveInput:
		var input: MoveInput = MoveInput.new()
		input.direction.y = -1.0
		return input
	await wait(1.0)
	near(host.player.motor.velocity.length(), 4.0 * host.items.pace(), 0.15, "walking")
	host.items.pack().add(ItemStack.new(&"stone", 400))
	near(host.items.pace(), 0.4, 0.001, "never slower than this")


func test_full_backpack_leaves_the_rest() -> void:
	await _start(0, false)
	host.items.pack().add(ItemStack.new(&"club", 40))
	host.items.pack().add(ItemStack.new(&"rum", 4))
	host.items._put_down(ItemStack.new(&"rum", 5), host.items._state_of(1))
	await wait(0.2)
	var drop_id: int = host.items.drops.keys()[0]
	host.items.pick_up(drop_id)
	await wait(0.2)
	equal(host.items.drops[drop_id].stack.count + host.items.pack().total(&"rum"), _all(&"rum") - 6, "none lost")
	equal(host.interaction.prompt, "No room for %s" % host.items.drops[drop_id].stack.words(), "says so")
	host.use()
