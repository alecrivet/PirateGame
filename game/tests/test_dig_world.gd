extends NetTestCase
## Digging together, between whole games talking to each other in one process, on a real island.

const REAL_TIME := true
const SHARDS := 4
const PACK := ItemWorld.BACKPACK
const DIG := DigRules.Action.DIG
const RAISE := DigRules.Action.RAISE

var host: Game
## Inland, 2 m up, on ground that is level for a few meters around. The people start here.
var camp: Vector2i


func _init() -> void:
	port = 31700 + 50 * int(Options.number("shard"))


func after_each() -> void:
	await super.after_each()
	await wait(0.1)


func _start(guests: int) -> Array[Game]:
	host = _game()
	camp = _level_ground(host.digging.terrain)
	host.net.host(Transport.direct_host(port), "Host")
	var games: Array[Game] = [host]
	for i: int in guests:
		games.append(_join("Guest%d" % i))
	for i: int in games.size():
		await _arrived(games[i])
		await _stand(games[i], camp + Vector2i(0, i * 2))
		await _equip(games[i])
	await wait(0.3)
	return games


func _game() -> Game:
	var game: Game = Game.new(World.new(1))
	add_game_branch(game)
	return game


func _join(title: String) -> Game:
	var game: Game = _game()
	game.net.join(Transport.direct_client("127.0.0.1", port), title)
	return game


func _arrived(game: Game) -> void:
	check(await until(func() -> bool: return game.player != null and not game.player.frozen and game.items.pack() != null, 10.0), "arrived")
	game.player.read_input = func() -> MoveInput: return MoveInput.new()


func _stand(game: Game, column: Vector2i) -> void:
	game.player.place(Transform3D(Basis.IDENTITY, Vector3(column.x + 0.5, _height(column) + 0.05, column.y + 0.5)))
	check(await until(func() -> bool: return not game.player.frozen, 5.0), "stands")


func _level_ground(land: TerrainData) -> Vector2i:
	var inland: Vector3 = host.ground.dock_transform() * Vector3(0, 0, 40)
	var middle: Vector2i = Vector2i(floori(inland.x), floori(inland.z))
	for ring: int in 60:
		for x: int in range(-ring, ring + 1):
			# Only the edge: the inside was looked at before.
			for z: int in range(-ring, ring + 1, 1 if absi(x) == ring else maxi(ring * 2, 1)):
				var spot: Vector2i = middle + Vector2i(x, z)
				if land.height(spot.x, spot.y) != 2:
					continue
				var level: bool = true
				for i: int in 35:
					level = level and land.height(spot.x + i % 5 - 2, spot.y + floori(i / 5.0) - 1) == land.height(spot.x, spot.y)
				if level:
					return spot
	check(false, "no level ground")
	return middle


func _height(column: Vector2i) -> int:
	return host.digging.terrain.height(column.x, column.y)


## Puts a new shovel in someone's hands.
func _equip(game: Game) -> void:
	host.items.give(game.net.my_id(), ItemStack.new(&"shovel", 1))
	check(await until(func() -> bool: return _shovel(game) >= 0, 2.0), "has a shovel")
	game.hands.choose(_shovel(game))
	check(await until(func() -> bool: return game.hands.held_by(game.net.my_id()) == &"shovel", 2.0), "holds it")


func _shovel(game: Game) -> int:
	return game.items.pack().slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.kind == &"shovel")


## How many blocks of land someone carries.
func _ground(game: Game) -> int:
	var sum: int = 0
	for stack: ItemStack in game.items.pack().slots:
		sum += stack.count if stack != null and ItemCatalog.kind(stack.kind).is_ground() else 0
	return sum


## Digs or piles up one block, as the tool does. Returns the host's answer.
func _use(game: Game, action: DigRules.Action, column: Vector2i) -> String:
	var plan: DigRules.Plan = game.digging.plan(action, column)
	if plan.refusal != "":
		return plan.refusal
	var answers: Array[String] = []
	game.digging.answered.connect(func(reason: String) -> void: answers.append(reason), CONNECT_ONE_SHOT)
	game.digging.ask(plan)
	if not await until(func() -> bool: return not answers.is_empty(), 2.0):
		return "no answer"
	await wait(ItemCatalog.kind(&"shovel").dig_seconds)
	return answers[0]


## The finish line: two friends dig a moat, and a third, who joins late, falls into it.
func test_a_moat_for_a_late_friend() -> void:
	var games: Array[Game] = await _start(1)
	var moat: Array[Vector2i] = []
	for z: int in range(-1, 3):
		moat.append(camp + Vector2i(2, z))
	for depth: int in 2:
		for i: int in moat.size():
			equal(await _use(games[i % 2], DIG, moat[i]), "", "%d digs %s" % [i % 2, moat[i]])
	await wait(0.2)
	var top: int = _height(camp)
	for column: Vector2i in moat:
		for game: Game in games:
			equal(game.digging.terrain.height(column.x, column.y), top - 2, "everyone sees the moat")
	equal([_ground(host), _ground(games[1])], [4, 4], "four blocks each")
	var late: Game = _join("Late")
	await _arrived(late)
	equal(late.digging.terrain.changes(), host.digging.terrain.changes(), "the late friend has the same land")
	await _stand(late, camp + Vector2i(1, 1))
	late.player.camera.yaw = 0.0
	late.player.read_input = func() -> MoveInput:
		var input: MoveInput = MoveInput.new()
		input.direction.x = 1.0
		return input
	check(await until(func() -> bool: return late.player.motor.is_on_floor() and late.player.motor.position.y < top - 1.9, 4.0),
			"falls in, at %s" % late.player.motor.position)
	near(late.player.motor.position.y, top - 2, 0.1, "and stands on the bottom")
	await wait(0.5)
	near(host.remotes[late.net.my_id()].position.y, top - 2, 0.15, "the host sees them down there")
	equal(await _use(host, RAISE, Vector2i(floori(late.player.motor.position.x), floori(late.player.motor.position.z))),
			"Someone is standing there", "nobody gets buried")


func test_the_host_checks_everything() -> void:
	var games: Array[Game] = await _start(1)
	var guest: Game = games[1]
	var said: Array[String] = []
	guest.digging.answered.connect(func(reason: String) -> void: said.append(reason))
	var own: Vector2i = camp + Vector2i(2, 2)
	var dock: Vector3 = host.ground.dock_transform() * Vector3(0, 0, -5)
	var tries: Array[Array] = [
		[camp + Vector2i(15, 0), 0, false, "Too far away"],
		[own, 1, false, ""],
		[own, 0, true, "Nothing to pile up. Dig some first"],
		[Vector2i(floori(dock.x), floori(dock.z)), 0, false, "Too far away"],
	]
	for attempt: Array in tries:
		said.clear()
		guest.digging._dig.rpc_id(1, attempt[0], _height(attempt[0]) + attempt[1], attempt[2])
		check(await until(func() -> bool: return not said.is_empty(), 1.0), "always answers")
		equal(said, [attempt[3]] as Array[String], "%s" % [attempt])
	var shovel: int = _shovel(guest)
	for slot: int in [0, -7, 999]:
		guest.hands.choose(slot)
		await wait(0.1)
		guest.digging._dig.rpc_id(1, own, _height(own), false)
	await wait(0.2)
	check(host.digging.terrain.changes().is_empty(), "nothing changed")
	guest.hands.choose(shovel)
	await wait(0.1)
	for i: int in 10:
		guest.digging._dig.rpc_id(1, own, _height(own) - i, false)
	await wait(0.3)
	equal(host.digging.terrain.changes().size(), 1, "dug")
	check(_height(camp) - _height(own) <= 2, "but not ten at once: %d" % (_height(camp) - _height(own)))


## Two people see the same block, and both go for it.
func test_one_block_is_dug_once() -> void:
	var games: Array[Game] = await _start(1)
	var column: Vector2i = camp + Vector2i(1, 1)
	for game: Game in games:
		game.digging.ask(game.digging.plan(DIG, column))
	await wait(0.4)
	for game: Game in games:
		equal(game.digging.terrain.height(column.x, column.y), _height(camp) - 1, "one block deep")
	equal(_ground(host) + _ground(games[1]), 1, "one block to share")


func test_a_full_backpack_drops_it() -> void:
	await _start(0)
	host.items.pack().add(ItemStack.new(&"club", 23))
	equal(await _use(host, DIG, camp + Vector2i(1, 1)), "", "digs")
	equal(host.items.drops.size(), 1, "by their feet")
	equal(host.items.pack().slots.find(null), -1, "full")
	var kind: StringName = host.digging.plan(DIG, camp + Vector2i(1, 1)).item
	equal(host.items.drops.values()[0].stack.kind if host.items.drops.size() == 1 else &"", kind, "what was dug")


func test_things_on_the_ground_go_along() -> void:
	var games: Array[Game] = await _start(1)
	host.items.drop(PACK, 0, 1)
	await wait(0.2)
	var drop: DroppedItem = host.items.drops.values()[0]
	var id: int = drop.id
	var column: Vector2i = Vector2i(floori(drop.spot.x), floori(drop.spot.z))
	equal(await _use(host, DIG, column), "", "digs under it")
	for game: Game in games:
		near(game.items.drops[id].spot.y, _height(column), 0.01, "lies on the bottom")
	await _stand(host, camp + Vector2i(0, -1))
	equal(await _use(host, RAISE, column), "", "piles up under it")
	for game: Game in games:
		near(game.items.drops[id].spot.y, _height(column), 0.01, "lies on top again")
	while _height(column) >= 0:
		equal(await _use(host, DIG, column), "", "down to the sea")
	check(host.items.drops[id].afloat, "floats once it's under water")


## A palm goes down and up with the ground it stands on, for a friend who joins late too.
func test_digging_under_a_palm() -> void:
	await _start(0)
	var land: TerrainData = host.digging.terrain
	var palm: PropSpot = null
	var palm_at: Vector2i
	var chunk: Vector2i
	for step: int in 200:
		var near_chunk: Vector2i = TerrainData.chunk_at(camp.x, camp.y) + Vector2i(step % 5 - 2, floori(step / 5.0) % 5 - 2)
		for spot: PropSpot in land.generator.props(near_chunk):
			var at: Vector2i = Vector2i(floori(spot.transform.origin.x), floori(spot.transform.origin.z))
			if palm == null and not PropCatalog.kind(spot.kind).wide and land.height(at.x, at.y) >= 2 and host.digging.rules.plan(
					DIG, at, spot.transform.origin, host.items.pack()).refusal == "":
				palm = spot
				palm_at = at
				chunk = near_chunk
	check(palm != null, "a palm near the camp")
	await _stand(host, palm_at + Vector2i(1, 1))
	var before: int = land.height(palm_at.x, palm_at.y)
	for part: Array in [[DIG, before - 1], [DIG, before - 2], [RAISE, before - 1], [RAISE, before]]:
		equal(await _use(host, part[0], palm_at), "", "digs or piles up under it")
		equal(land.height(palm_at.x, palm_at.y), part[1], "the ground")
		check(await until(func() -> bool: return _prop_height(host, chunk, palm_at) == part[1], 2.0), "the palm stands on it")
	host.items.pack().add(ItemStack.new(&"sand", 2))
	equal(await _use(host, RAISE, palm_at), "", "piles up a mound under it")
	check(await until(func() -> bool: return _prop_height(host, chunk, palm_at) == before + 1, 2.0), "the palm stands on top")
	var late: Game = await _join_late()
	await _stand(late, palm_at + Vector2i(-1, 1))
	check(await until(func() -> bool: return _prop_height(late, chunk, palm_at) == before + 1, 5.0), "and does for a late friend")


## Whatever stands on this column, or -999.
func _prop_height(game: Game, chunk: Vector2i, column: Vector2i) -> int:
	var streamer: ChunkStreamer = (game.ground as World).streamer
	for spot: PropSpot in (streamer.props_in(chunk) if streamer.has_chunk(chunk) else [] as Array[PropSpot]):
		if Vector2i(floori(spot.transform.origin.x), floori(spot.transform.origin.z)) == column:
			return roundi(spot.transform.origin.y)
	return -999


func _join_late() -> Game:
	var late: Game = _join("Late")
	await _arrived(late)
	return late


## Going down in the middle of a dig ends it, and being hauled up brings it back.
func test_nobody_digs_while_down() -> void:
	var games: Array[Game] = await _start(1)
	var guest: Game = games[1]
	var id: int = guest.net.my_id()
	var column: Vector2i = camp + Vector2i(1, 1)
	equal(await _use(guest, DIG, column), "", "digs")
	host.conditions.pour(ConditionWorld.player(id), &"body", {&"wounds": 1.0})
	check(await until(func() -> bool: return not guest.conditions.able(id), 2.0), "goes down")
	await _use(guest, DIG, column)
	equal(_height(column), _height(camp) - 1, "can't dig, even by asking directly")
	host.conditions.heal(ConditionWorld.player(id))
	check(await until(func() -> bool: return guest.conditions.able(id), 2.0), "up again")
	equal(await _use(guest, DIG, column), "", "digs on")
	equal(_height(column), _height(camp) - 2, "deeper")


## A block may still land on someone who walks in at the last moment.
func test_nobody_stays_buried() -> void:
	await _start(0)
	var before: float = host.player.motor.position.y
	host.digging._change.rpc(camp, _height(camp) + 2, IslandGenerator.Surface.SAND, &"sand", 1)
	await wait(0.6)
	near(host.player.motor.position.y, before + 2.0, 0.1, "lifted on top")
	check(host.player.motor.is_on_floor(), "standing")


func test_standing_still_while_others_dig_nearby() -> void:
	var games: Array[Game] = await _start(1)
	var lowest: Array[float] = [INF]
	get_tree().physics_frame.connect(func() -> void:
		if is_instance_valid(host) and host.player != null:
			lowest[0] = minf(lowest[0], host.player.motor.position.y))
	var before: float = host.player.motor.position.y
	for i: int in 4:
		await _use(games[1], DIG, camp + Vector2i(1, 2))
	near(lowest[0], before, 0.03, "the ground never gives way")


## Jump, and pile up under your own feet: the way out of a hole with no way out.
func test_jumping_onto_your_own_pile() -> void:
	var games: Array[Game] = await _start(1)
	var guest: Game = games[1]
	var under: Vector2i = camp + Vector2i(0, 2)
	host.items.give(guest.net.my_id(), ItemStack.new(&"sand", 5))
	await wait(0.2)
	equal(guest.digging.plan(RAISE, under).refusal, "You're standing there. Jump!", "not while standing")
	var before: float = guest.player.motor.position.y
	guest.player.motor.velocity.y = 7.0
	check(await until(func() -> bool: return guest.player.motor.position.y > before + 1.02, 1.0), "jumps")
	guest.digging.ask(guest.digging.plan(RAISE, under))
	await wait(0.8)
	near(guest.player.motor.position.y, before + 1.0, 0.05, "one block higher")


## A hole below sea level has the sea in it, so you swim. A shovel gets you out: a swimmer can't climb
## onto a bank that is above the water until it's dug down.
func test_in_and_out_of_a_flooded_hole() -> void:
	await _start(0)
	var top: int = _height(camp)
	# A beach one block above the sea, with a hole in it.
	for x: int in range(-2, 6):
		for z: int in range(-2, 3):
			var column: Vector2i = camp + Vector2i(x, z)
			var wanted: int = -3 if x in [2, 3] else 1
			host.digging._change.rpc(column, maxi(wanted, top - 8), IslandGenerator.Surface.SAND, &"sand", 1)
	await wait(0.5)
	await _stand(host, camp)
	host.player.camera.yaw = 0.0
	var jumps: Array[bool] = [false]
	host.player.read_input = func() -> MoveInput:
		var input: MoveInput = MoveInput.new()
		input.direction.x = 1.0
		input.jump = jumps[0]
		return input
	check(await until(func() -> bool: return host.player.motor.mode == PlayerMotor.Mode.SWIM, 3.0), "swims, not walks along the bottom")
	await wait(1.0)
	equal(await _use(host, DIG, Vector2i(camp.x + 4, floori(host.player.motor.position.z))), "", "digs down the bank while swimming")
	jumps[0] = true
	check(await until(func() -> bool: return host.player.motor.position.x > camp.x + 5.3 and host.player.motor.mode == PlayerMotor.Mode.LAND, 5.0),
			"and climbs out on the other side, at %s" % (host.player.motor.position - Vector3(camp.x, 0, camp.y)))


func test_a_late_friend_gets_5000_columns() -> void:
	await _start(0)
	var changes: Dictionary[Vector2i, Vector2i] = {}
	var land: TerrainData = host.digging.terrain
	for x: int in 100:
		for z: int in 50:
			var column: Vector2i = Vector2i(x - 50, z - 25)
			changes[column] = Vector2i(land.generator.height(column.x, column.y) - 1 - (x + z) % 3, land.generator.surface(column.x, column.y))
	land.load_changes(changes)
	equal(land.changes().size(), 5000, "changed")
	print("  5,000 dug columns take %d bytes" % LandCodec.pack(land.changes()).size())
	var late: Game = _join("Late")
	await _arrived(late)
	equal(late.digging.terrain.changes(), changes, "all there")
	late.net.leave()
	check(late.digging.terrain.changes().is_empty(), "not taken along into another game")


func test_ships_are_not_built_into() -> void:
	await _start(0)
	var ship: Ship = host.ships[Game.SLOOP]
	# Somewhere shallow and clear of the harbor.
	ship.state.position = Vector2(camp) + Vector2(3, 0)
	host.items.give(1, ItemStack.new(&"sand", 5))
	host._place_ships()
	equal(host.digging.plan(RAISE, camp + Vector2i(2, 0)).refusal, "The ship is in the way", "refused")
	equal(host.digging.plan(DIG, camp + Vector2i(2, 0)).refusal, "", "but it can be dug free")


func test_switched_off() -> void:
	host = _game()
	host.net.features.override(&"digging", false)
	camp = _level_ground(host.digging.terrain)
	var column: Vector2i = camp + Vector2i(1, 0)
	host.net.host(Transport.direct_host(port), "Host")
	await _arrived(host)
	await _stand(host, camp)
	await _equip(host)
	host.digging.terrain.set_column(column.x, column.y, _height(column) - 2, IslandGenerator.Surface.SAND)
	var late: Game = _join("Late")
	await _arrived(late)
	check(not late.digging.is_on(), "off for guests too")
	equal(late.digging.terrain.changes(), host.digging.terrain.changes(), "but land that was dug before is still sent")
	host.digging._dig.rpc_id(1, camp + Vector2i(0, 1), _height(camp + Vector2i(0, 1)), false)
	await wait(0.2)
	equal(host.digging.terrain.changes().size(), 1, "and nobody can dig, even by asking directly")
	host.rules.switch(&"digging", true)
	await wait(0.2)
	check(late.digging.is_on(), "on again for everyone")
	equal(await _use(host, DIG, column), "", "and it goes on where it stopped")
	equal(host.digging.terrain.changes().size(), 1, "in the same hole")


func test_the_speed_dial() -> void:
	await _start(0)
	near(host.digging.seconds_for(1), ItemCatalog.kind(&"shovel").dig_seconds, 0.001, "as in the data")
	host.rules.turn("dig.speed", 10.0)
	near(host.digging.seconds_for(1), ItemCatalog.kind(&"shovel").dig_seconds / 10.0, 0.001, "ten times as fast")
	host.rules.turn("dig.reach", 12.0)
	equal(host.digging.plan(DIG, camp + Vector2i(8, 0)).refusal, "", "and three times as far")


func test_flat_ground_cannot_be_dug() -> void:
	host = Game.new()
	add_game_branch(host)
	host.net.host(Transport.direct_host(port), "Host")
	await _arrived(host)
	await _equip(host)
	check(not host.digging.is_on(), "off")
	host.digging._dig.rpc_id(1, Vector2i.ZERO, 2, false)
	await wait(0.2)
	check(host.digging.terrain == null, "nothing to change")
