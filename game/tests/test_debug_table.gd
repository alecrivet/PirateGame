extends NetTestCase
## The table with one of everything, for trying things out.

const REAL_TIME := true


func _init() -> void:
	port = 30150


func _game(debug: bool, title: String, hosting: bool) -> Game:
	var game: Game = Game.new()
	add_game_branch(game)
	game.net.features.override(&"debug_table", debug)
	if hosting:
		game.net.host(Transport.direct_host(port), title)
	else:
		game.net.join(Transport.direct_client("127.0.0.1", port), title)
	check(await until(func() -> bool: return game.player != null and game.items.pack() != null, 5.0), title + " arrived")
	await wait(0.3)
	return game


func _kinds(game: Game) -> Array:
	var found: Array = game.items.drops.values().map(func(d: DroppedItem) -> StringName: return d.stack.kind)
	found.sort()
	return found


func _every_kind() -> Array:
	var all: Array = Array(ItemCatalog.kinds().keys())
	all.sort()
	return all


func _drop_of(game: Game, kind: StringName) -> DroppedItem:
	for drop: DroppedItem in game.items.drops.values():
		if drop.stack.kind == kind:
			return drop
	return null


func test_there_is_room_for_a_hundred() -> void:
	for count: int in [1, 10, 11, 100]:
		var raft: Rect2 = DebugTable.raft(count)
		for i: int in count:
			var spot: Vector3 = DebugTable.place(i)
			check(raft.grow(-0.5).has_point(Vector2(spot.x, spot.z)), "%d of %d is on the raft" % [i, count])
			for j: int in i:
				check(spot.distance_to(DebugTable.place(j)) > 0.99, "%d and %d lie apart" % [i, j])


func test_not_there_normally() -> void:
	var game: Game = await _game(false, "Host", true)
	equal([game.items.drops.size(), game.get_node("DebugTable").get_child_count(), game.ground.obstacles.size()], [0, 0, 0], "nothing")


func test_a_late_guest_sees_everything_and_what_they_take_comes_back() -> void:
	var host: Game = await _game(true, "Host", true)
	equal(_kinds(host), _every_kind(), "one of everything")
	# The guest didn't ask for it: the host's choice counts.
	var guest: Game = await _game(false, "Guest", false)
	equal(_kinds(guest), _every_kind(), "the guest sees it all")
	check(guest.get_node("DebugTable").get_child_count() > 0, "and has the raft")
	var club: DroppedItem = _drop_of(guest, &"club")
	near(club.position.y, guest.ground.dock_transform().origin.y + 0.8, 0.01, "on the table")
	var beside: Vector3 = club.position + Vector3(-1.0, -0.75, 0.0)
	guest.player.place(Transform3D(Basis.IDENTITY, beside))
	await wait(0.6)
	near(guest.player.motor.world_position().y, guest.ground.dock_transform().origin.y, 0.05, "stands on the raft")
	equal(guest.interaction.prompt, "Pick up Club", "prompt")
	guest.use()
	check(await until(func() -> bool: return guest.items.pack().total(&"club") == 1, 1.0), "has it")
	check(not &"club" in _kinds(guest), "the place is empty")
	check(await until(func() -> bool: return _kinds(guest) == _every_kind(), 3.0), "there's another one")
	equal(_kinds(host), _every_kind(), "just one, for the host too")


func test_ships_stay_out_and_it_goes_when_the_game_ends() -> void:
	var game: Game = await _game(true, "Host", true)
	var middle: Vector2 = DebugTable.raft(ItemCatalog.kinds().size()).get_center()
	var spot: Vector3 = game.ground.dock_transform() * Vector3(middle.x, 0.0, middle.y)
	check(game.ground.is_blocked(Vector2(spot.x, spot.z), 1.0), "ships can't sail through it")
	check(not game.ground.is_blocked(game.ground.berth_position(5.0), 1.0), "the berth is free")
	game.net.leave()
	await wait(0.1)
	check(not game.ground.is_blocked(Vector2(spot.x, spot.z), 1.0), "open water again")
	equal(game.get_node("DebugTable").get_child_count(), 0, "gone")


func test_the_host_switches_it_while_everyone_plays() -> void:
	var host: Game = await _game(false, "Host", true)
	var guest: Game = await _game(false, "Guest", false)
	host.items.drop(ItemWorld.BACKPACK, 0, 1)
	await wait(0.3)
	host.rules.switch(&"debug_table", true)
	check(await until(func() -> bool: return guest.items.drops.size() == _every_kind().size() + 1, 3.0), "one of everything appears for the guest")
	# Each PC puts its raft out on its own next step.
	for game: Game in [host, guest]:
		check(await until(func() -> bool: return game.get_node("DebugTable").get_child_count() > 0, 1.0), "with the raft")
	host.rules.switch(&"debug_table", false)
	check(await until(func() -> bool: return guest.items.drops.size() == 1, 3.0), "only what the host dropped is left")
	for game: Game in [host, guest]:
		check(await until(func() -> bool: return game.get_node("DebugTable").get_child_count() + game.ground.obstacles.size() == 0, 1.0), "the raft is gone")
