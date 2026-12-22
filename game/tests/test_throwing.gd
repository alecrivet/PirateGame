extends NetTestCase
## Items thrown between whole games talking to each other in one process, on flat ground.

const REAL_TIME := true
const SHARDS := 4
const SHIP := Game.SLOOP
const KIND := &"coconut"

var host: Game
var friend: Game


func _init() -> void:
	port = 31300 + 50 * int(Options.number("shard"))


func after_each() -> void:
	await super.after_each()
	await wait(0.1)


func _start(aboard: bool) -> void:
	host = _game(aboard)
	host.net.host(Transport.direct_host(port), "Host")
	friend = _join(aboard)
	for game: Game in [host, friend]:
		check(await until(func() -> bool: return game.player != null and game.items.pack() != null, 5.0), "arrived")
	await wait(0.3)


func _game(aboard: bool) -> Game:
	var game: Game = Game.new()
	game.start_aboard = aboard
	add_game_branch(game)
	return game


func _join(aboard: bool) -> Game:
	var game: Game = _game(aboard)
	game.net.join(Transport.direct_client("127.0.0.1", port), "Friend")
	return game


func _id(game: Game) -> int:
	return game.net.my_id()


## Leaves someone with one item, in their hands.
func _arm(game: Game, kind: StringName = KIND) -> void:
	var pack: Storage = host.items.pack_of(_id(game))
	pack.slots.fill(null)
	pack.add(ItemStack.new(kind, 1))
	host.items._share(_id(game), [ItemWorld.BACKPACK])
	game.hands.choose(0)
	await wait(0.25)
	equal(game.hands.held_by(_id(game)), kind, "in hand")


## The friend stands on the ground with the item, and the host 6 m ahead with an empty backpack.
func _face_off() -> void:
	await _start(false)
	await _arm(friend)
	host.items.pack().slots.fill(null)
	friend.player.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)))
	host.player.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -6)))
	friend.player.camera.pitch = 0.0
	await wait(0.6)


## Wherever it is, on the host: in backpacks, in the air or lying around.
func _everywhere() -> int:
	var sum: int = host.throwing.flying.size()
	for player: int in host.net.players:
		sum += host.items.pack_of(player).total(KIND)
	for drop: DroppedItem in host.items.drops.values():
		sum += drop.stack.count if drop.stack.kind == KIND else 0
	return sum


func test_aiming_gets_there() -> void:
	for away: Vector3 in [Vector3(0, 0, -10), Vector3(4, 2, 6), Vector3(-8, -3, 0)]:
		for moving: Vector3 in [Vector3.ZERO, Vector3(3, 0, -2)]:
			var aim: Vector3 = Throwing.aim_at(away, moving, 17.0, 14.0)
			near(aim.length(), 1.0, 0.001, "a direction")
			var closest: float = INF
			for i: int in 300:
				var t: float = i * 0.01
				closest = minf(closest, (aim * 17.0 * t + Vector3.DOWN * 7.0 * t * t).distance_to(away + moving * t))
			check(closest < 0.25, "gets to %s moving %s, but missed by %.2f m" % [away, moving, closest])
	equal(Throwing.aim_at(Vector3(0, 0, -80), Vector3.ZERO, 17.0, 14.0), Vector3.ZERO, "too far")


func test_only_told_to_catch_what_you_can_reach() -> void:
	check(Throwing.comes_near(Vector3(0, 0, -6), Vector3(0, 2, 14)), "at you")
	check(not Throwing.comes_near(Vector3(0, 0, -6), Vector3(0, 2, -14)), "away from you")
	check(not Throwing.comes_near(Vector3(3, 0, -6), Vector3(0, 2, 14)), "past you")
	check(not Throwing.comes_near(Vector3(0, 0, -20), Vector3(0, 4, 14)), "not yet")


func test_catching() -> void:
	await _face_off()
	var seen: Array[int] = [0, 0]
	host.throwing.caught.connect(func(player: int, _at: Vector3) -> void: seen[0] = player)
	friend.throwing.caught.connect(func(player: int, _at: Vector3) -> void: seen[1] = player)
	friend.throwing.throw()
	check(await until(func() -> bool: return host.interaction.kind == &"catch", 1.0), "the host is told to catch")
	equal(host.interaction.prompt, "Catch the Coconut!", "prompt")
	host.use()
	check(await until(func() -> bool: return seen == [1, 1], 1.0), "caught, and both see it")
	equal(host.items.pack().total(KIND), 1, "it's in the catcher's backpack")
	equal(friend.items.pack().total(KIND), 0, "and out of the thrower's")
	equal([_everywhere(), friend.throwing.flying.size()], [1, 0], "there's still just one")
	check(host.player.motor.velocity.length() < 1.0, "no bonk")


func test_missing_the_catch_bonks_you() -> void:
	await _face_off()
	var bonks: Array[int] = [0]
	friend.throwing.bonked.connect(func(player: int, _at: Vector3) -> void: bonks[0] = player)
	friend.throwing.throw()
	check(await until(func() -> bool: return host.player.motor.velocity.length() > 2.0, 1.5), "knocked back")
	check(await until(func() -> bool: return friend.items.drops.size() == 1, 1.0), "it falls to the ground")
	equal([bonks[0], _everywhere()], [1, 1], "the friend sees the bonk, and there's still just one")


func test_a_full_backpack_cannot_catch() -> void:
	await _face_off()
	var pack: Storage = host.items.pack()
	for slot: int in pack.slots.size():
		pack.slots[slot] = ItemStack.new(&"club", 1)
	friend.throwing.throw()
	await until(func() -> bool: return host.interaction.kind == &"catch", 1.0)
	host.use()
	check(await until(func() -> bool: return friend.items.drops.size() == 1, 1.5), "it bonks them and falls")
	equal(_everywhere(), 1, "nothing is lost")


func test_hammering_the_key_does_not_keep_hands_out() -> void:
	await _face_off()
	var times: Array[int] = [0]
	host.throwing.reached_out.connect(func(_player: int) -> void: times[0] += 1)
	for i: int in 16:
		friend.throwing.reach_out()
		await wait(0.05)
	equal(times[0], 1, "once in 0.8 s")


func test_onto_a_ship_that_is_leaving() -> void:
	await _start(true)
	await _arm(friend)
	var ship: Ship = host.ships[SHIP]
	host.player.board(ship, ship.layout.points[&"spawn"])
	host.items.pack().slots.fill(null)
	# From well beside the ship, onto its deck, while it sails.
	ship.state.anchored = false
	ship.state.sail = 1.0
	check(await until(func() -> bool: return ship.state.speed > 1.5, 20.0), "under way")
	var spot: Vector3 = Vector3(0.0, 1.5, 0.5)
	var from: Vector3 = ship.pose() * Vector3(9.0, 3.0, 0.5)
	var drop: float = Tuning.number("throwing.drop")
	var aim: Vector3 = Throwing.aim_at(ship.pose() * spot - from, ship.velocity_at(from), 14.0, drop)
	host.throwing.launch(_id(friend), host.items.take_one(_id(friend), 0, KIND), from, aim * 14.0)
	check(await until(func() -> bool: return friend.items.drops.size() == 1 and host.items.drops.size() == 1, 4.0), "it lands")
	for game: Game in [host, friend]:
		var found: DroppedItem = game.items.drops.values()[0]
		equal(found.ship, game.ships[SHIP], "on the deck")
		near(found.spot.distance_to(spot), 0.0, 1.0, "where it was aimed, though the ship moved")
	var late: Game = _join(true)
	check(await until(func() -> bool: return late.items.drops.size() == 1, 5.0), "whoever joins later sees it lie there")
	check(late.items.drops.values()[0].ship == late.ships[SHIP], "on the deck too")
	equal(_everywhere() - host.items.pack_of(_id(late)).total(KIND), 1, "still just one")


func test_catching_your_own_the_moment_you_are_told() -> void:
	await _face_off()
	friend.player.camera.pitch = 1.35
	await wait(0.1)
	friend.throwing.throw()
	check(await until(func() -> bool: return friend.interaction.kind == &"catch", 3.0), "it comes back down")
	friend.use()
	check(await until(func() -> bool: return friend.items.pack().total(KIND) == 1, 1.5), "and pressing right away is soon enough")


func test_into_the_sea_it_floats() -> void:
	await _start(true)
	await _arm(friend)
	host.throwing.launch(_id(friend), host.items.take_one(_id(friend), 0, KIND), Vector3(200, 5, 200), Vector3(3, 0, 0))
	check(await until(func() -> bool: return friend.items.drops.size() == 1, 3.0), "it lands")
	check(friend.items.drops.values()[0].afloat, "and floats")


func test_nobody_throws_what_they_do_not_hold() -> void:
	await _face_off()
	friend.throwing._ask_throw.rpc_id(1, &"club", Vector3.FORWARD)
	for aim: Vector3 in [Vector3.ZERO, Vector3(NAN, 0, 0), Vector3(INF, 0, 0)]:
		friend.throwing._ask_throw.rpc_id(1, KIND, aim)
	await wait(0.2)
	equal([host.throwing.flying.size(), friend.items.pack().total(KIND)], [0, 1], "the host refuses")
	for game: Game in [host, friend]:
		game.net.features.override(&"throwing", false)
	friend.throwing.throw()
	friend.throwing._ask_throw.rpc_id(1, KIND, Vector3.FORWARD)
	await wait(0.2)
	equal([host.throwing.flying.size(), friend.items.pack().total(KIND)], [0, 1], "nor when it's switched off")


func test_heavy_things_do_not_go_far() -> void:
	check(Throwing.speed_of(ItemCatalog.kind(&"kitchen_knife")) > Throwing.speed_of(ItemCatalog.kind(&"grenade_launcher")) + 2.0, "a knife flies farther")
