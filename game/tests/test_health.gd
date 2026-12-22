extends GameTestCase
## Getting hurt, going down, being hauled up and healing.

const REAL_TIME := true
const SHARDS := 5
const USUAL: Dictionary[StringName, float] = {&"on": 1.0, &"inside": 1.0, &"body": 1.0, &"heart": 1.0, &"contact": 1.0}
## A spot on the first flat island, with its top 2 m above the sea.
const ON_LAND: Vector3 = Vector3(10.0, 2.05, 0.0)


func _init() -> void:
	port = 32000 + 50 * int(Options.number("shard"))


func after_each() -> void:
	await super.after_each()
	Tuning.reload()


func _pirate(liters: float) -> Things:
	var things: Things = Things.new()
	things.add(&"pirate/1", &"pirate").matter.pour(&"body", &"wounds", liters)
	things.step(0.0, USUAL)
	return things


func _has(things: Things, condition: StringName) -> int:
	return things.all[&"pirate/1"].conditions.level(condition)


func _arrive(clients: int) -> Array[Game]:
	var games: Array[Game] = await _start(clients, false)
	await wait(0.3)
	for i: int in games.size():
		_put(games[i], ON_LAND + Vector3(i * 1.2, 0.0, 0.0))
	await wait(0.4)
	return games


func _put(game: Game, at: Vector3) -> void:
	game.player.place(Transform3D(Basis.IDENTITY, at))


func _hurt(game: Game, liters: float) -> void:
	host.conditions.pour(ConditionWorld.player(game.net.my_id()), &"body", {&"wounds": liters})


func _level(game: Game, player: Game, id: StringName) -> int:
	return game.conditions.of(player.net.my_id()).level(id)


func test_down_means_nearly_full_and_not_a_little_hurt() -> void:
	equal([_has(_pirate(0.3), &"hurt") > 0, _has(_pirate(0.3), &"down")], [true, 0], "a little")
	equal([_has(_pirate(0.75), &"hurt"), _has(_pirate(0.75), &"down")], [6, 0], "a lot")
	equal([_has(_pirate(0.95), &"hurt"), _has(_pirate(0.95), &"down")], [8, 1], "nearly full")


func test_wounds_heal_by_themselves_but_hardly_while_down() -> void:
	var hurt: Things = _pirate(0.7)
	var down: Things = _pirate(1.0)
	for i: int in 30 * 4:
		hurt.step(0.25, USUAL)
		down.step(0.25, USUAL)
	check(_has(hurt, &"hurt") < 6, "healing")
	equal(_has(down, &"down"), 1, "still down")
	for i: int in 600 * 4:
		down.step(0.25, USUAL)
	equal(down.all[&"pirate/1"].conditions.current(), [] as Array[StringName], "even that ends")


func test_one_shot_never_downs_and_two_can() -> void:
	for gun: GunKind in GunCatalog.kinds().values():
		check(not gun.hit.is_empty(), "%s hurts" % gun.id)
		var one: float = gun.hit["body"]["wounds"] * gun.pellets
		check(one > 0.3 and one <= 0.75, "%s: one shot is %s liters" % [gun.id, one])
		equal(_has(_pirate(one), &"down"), 0, "%s: one" % gun.id)
		equal(_has(_pirate(one * 2.0), &"down"), 1, "%s: two" % gun.id)


func test_a_gun_with_a_bad_hit_is_named() -> void:
	var guns: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GunCatalog.PATH))
	guns["blunderbuss"]["hit"] = {"body": {"gravy": 1.0}}
	check(GunCatalog.check_text(JSON.stringify(guns)).contains("no substance called \"gravy\""), "named")
	guns["blunderbuss"]["hit"] = {"nose": {"wounds": 1.0}}
	check(GunCatalog.check_text(JSON.stringify(guns)).contains("can't be in the place \"nose\""), "place")


func test_a_condition_can_start_late() -> void:
	var bad: Dictionary = {"x": {"name": "X", "about": "X.", "most": 1, "look": "drips", "stats": {}, "from": -1}}
	equal(ConditionCatalog.check_text(JSON.stringify(bad)), "conditions.json: \"x\": \"from\" must be a number, at least 0", "named")


func test_everyone_sees_who_is_hurt_latecomers_too() -> void:
	var games: Array[Game] = await _arrive(1)
	_hurt(games[1], 0.6)
	await wait(0.4)
	var late: Game = _join(false, "Late")
	check(await until(func() -> bool: return late.player != null, 5.0), "arrived")
	await wait(0.5)
	for game: Game in [host, games[1], late]:
		equal([_level(game, games[1], &"hurt"), _level(game, games[1], &"down")], [5, 0], "hurt")
	check(late.remotes[games[1].net.my_id()].visual.has_node("Bonks"), "and it shows")
	Tuning.override("matter.mending_speed", 100.0)
	await wait(1.0)
	for game: Game in [host, games[1], late]:
		equal(_level(game, games[1], &"hurt"), 0, "healed")


func test_rum_numbs() -> void:
	var games: Array[Game] = await _arrive(1)
	host.conditions.pour(ConditionWorld.player(games[1].net.my_id()), &"inside", {&"rum": 1.0})
	_hurt(games[1], 0.9)
	await wait(0.4)
	equal(_level(host, games[1], &"down"), 0, "too merry to notice")
	check(_level(host, games[1], &"hurt") > 0, "but not unharmed")


func test_down_you_crawl_and_a_friend_hauls_you_up() -> void:
	var games: Array[Game] = await _arrive(1)
	var friend: Game = games[1]
	var rum: int = friend.items.pack().slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.kind == &"rum")
	check(friend.items.can_use(rum), "could drink")
	_hurt(friend, 1.0)
	await wait(0.6)
	equal(_level(host, friend, &"down"), 1, "down")
	check(friend.player.motor.spring == 0.0 and friend.player.motor.pace < 0.3 and friend.player.motor.pace > 0.0, "crawls")
	check(not friend.items.can_use(rum), "no drinking")
	friend.items._use.rpc_id(1, rum, &"rum")
	await wait(0.3)
	equal(friend.items.pack().total(&"rum"), 1, "nor by asking the host")
	check(host.remotes[friend.net.my_id()].visual.slump > 30.0, "lies there for all to see")
	check(friend.player.visual.slump > 30.0, "and knows it")
	equal(friend.interaction.kind, &"", "can't help themselves")
	equal(host.interaction.kind, &"help", "but a friend can")
	host.use()
	await wait(0.6)
	for game: Game in [host, friend]:
		equal(_level(game, friend, &"down"), 0, "up")
		check(_level(game, friend, &"hurt") > 0 and _level(game, friend, &"patched") == 1, "patched, not healed")
	check(friend.player.motor.world_position().distance_to(ON_LAND) < 4.0, "where they were")


## Every solid part of a pirate as drawn, measured from their feet.
func _bounds(visual: PirateVisual) -> AABB:
	var found: AABB = AABB()
	var first: bool = true
	for part: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = part.global_transform * part.get_aabb()
		found = box if first else found.merge(box)
		first = false
	found.position -= visual.global_position
	return found


func test_a_downed_friend_lies_on_the_ground_and_calls_for_help() -> void:
	var games: Array[Game] = await _arrive(1)
	var seen: PirateVisual = host.remotes[games[1].net.my_id()].visual
	check(_bounds(seen).end.y > 1.6, "standing tall")
	_hurt(games[1], 1.0)
	await wait(1.0)
	var box: AABB = _bounds(seen)
	check(box.end.y < 1.1, "lies low: %s" % box)
	check(box.position.y > -0.15, "not sunk into the ground: %s" % box)
	check(Vector2(box.get_center().x, box.get_center().z).length() < 0.6, "over where they are: %s" % box)
	check(seen.get_node("Sos").global_basis.y.dot(Vector3.UP) > 0.99, "the call for help goes up")
	host.use()
	await wait(1.0)
	check(_bounds(seen).end.y > 1.6, "standing again")
	check(not seen.has_node("Sos") and seen.has_node("Patched"), "and it shows")


func test_the_screen_shows_how_hurt_you_are() -> void:
	var games: Array[Game] = await _arrive(1)
	var hud: Hud = Hud.new()
	hud.game = games[1]
	add_child(hud)
	await wait(0.2)
	var view: HealthView = hud.find_children("*", "Control", false, false).filter(func(n: Node) -> bool: return n is HealthView)[0]
	equal([view.harm(), view.words()], [0.0, ""], "nothing while you're fine")
	_hurt(games[1], 0.5)
	await wait(0.4)
	equal([view.harm(), view.words()], [4.0, ""], "half gone")
	_hurt(games[1], 0.6)
	await wait(0.4)
	equal(view.harm(), 8.0, "all gone")
	check(view.words().contains("Back to the dock in"), "told what happens next: " + view.words())
	hud.queue_free()


func test_too_far_to_help() -> void:
	var games: Array[Game] = await _arrive(1)
	_put(games[1], ON_LAND + Vector3(9.0, 0.0, 0.0))
	_hurt(games[1], 1.0)
	await wait(0.6)
	equal(host.interaction.kind, &"", "nothing to do from here")
	host.rescue._help.rpc_id(1, games[1].net.my_id())
	await wait(0.3)
	equal(_level(host, games[1], &"down"), 1, "the host checks")


func test_alone_you_wake_at_the_dock_soon() -> void:
	await _arrive(0)
	Tuning.override("matter.alone_seconds", 1.0)
	_hurt(host, 1.0)
	await wait(0.5)
	equal(_level(host, host, &"down"), 1, "down")
	check(await until(func() -> bool: return _level(host, host, &"down") == 0, 2.0), "up again")
	await wait(0.2)
	check(host.player.motor.world_position().distance_to(host.ground.dock_spawn().origin) < 1.5, "at the dock")
	equal(_level(host, host, &"hurt"), 0, "good as new")


func test_with_friends_about_you_get_time() -> void:
	var games: Array[Game] = await _arrive(1)
	Tuning.override("matter.alone_seconds", 0.5)
	Tuning.override("matter.give_up_seconds", 3.0)
	_put(games[1], ON_LAND + Vector3(9.0, 0.0, 0.0))
	_hurt(games[1], 1.0)
	await wait(1.5)
	equal(_level(host, games[1], &"down"), 1, "waiting for a friend")
	check(await until(func() -> bool: return _level(host, games[1], &"down") == 0, 4.0), "nobody came")
	await wait(0.5)
	check(games[1].player.motor.world_position().distance_to(host.ground.dock_spawn().origin) < 1.5, "at the dock")


func test_the_wheel_is_let_go() -> void:
	var games: Array[Game] = await _start(1, true)
	await wait(0.3)
	host.player.board(host.ships[Game.SLOOP], host.ships[Game.SLOOP].layout.points[&"wheel"])
	await wait(0.3)
	host.use()
	await wait(0.3)
	equal(host.ships[Game.SLOOP].state.wheel_holder, 1, "steering")
	_hurt(games[0], 1.0)
	await wait(0.3)
	equal(host.ships[Game.SLOOP].state.wheel_holder, 0, "let go")
	host.use()
	host._use_ship.rpc_id(1, Game.SLOOP, &"wheel")
	await wait(0.3)
	equal(host.ships[Game.SLOOP].state.wheel_holder, 0, "and can't take it")


func test_a_hard_fall_hurts_and_a_hop_or_a_dive_never() -> void:
	var games: Array[Game] = await _arrive(1)
	var faller: Game = games[1]
	faller.player.read_input = func() -> MoveInput:
		var input: MoveInput = MoveInput.new()
		input.jump = true
		return input
	await wait(1.5)
	equal(_level(host, faller, &"hurt"), 0, "jumping")
	faller.player.read_input = func() -> MoveInput: return MoveInput.new()
	_put(faller, ON_LAND + Vector3(1.2, 3.5, 0.0))
	await wait(1.0)
	equal(_level(host, faller, &"hurt"), 0, "a small drop")
	_put(faller, Vector3(300.0, 20.0, 300.0))
	await wait(2.0)
	equal(_level(host, faller, &"hurt"), 0, "into the sea")
	_put(faller, ON_LAND + Vector3(1.2, 9.0, 0.0))
	await wait(1.3)
	for game: Game in [host, faller]:
		check(_level(game, faller, &"hurt") >= 3 and _level(game, faller, &"down") == 0, "off a cliff")


func test_a_shot_hurts_as_much_as_the_host_says() -> void:
	var games: Array[Game] = await _arrive(1)
	var gun: GunKind = GunCatalog.kind(&"grenade_launcher")
	# The blast also throws them, and a landing is a fall like any other.
	Tuning.override("matter.shot_harm", 0.0)
	Tuning.override("matter.fall_bruising", 0.0)
	host.guns._burst_at(gun, host.world_place(host.state_of(games[1].net.my_id())))
	await wait(2.5)
	equal(_level(host, games[1], &"hurt"), 0, "friendly fire off")
	Tuning.reload()
	_put(games[1], ON_LAND + Vector3(1.2, 0.0, 0.0))
	await wait(0.5)
	# The worst one shot can do: right under their feet, and then the landing.
	host.guns._burst_at(gun, host.world_place(host.state_of(games[1].net.my_id())))
	await wait(2.5)
	check(_level(host, games[1], &"hurt") >= 5, "hurt: %d" % _level(host, games[1], &"hurt"))
	equal(_level(host, games[1], &"down"), 0, "not down")


func test_switched_off_nobody_gets_hurt() -> void:
	var games: Array[Game] = await _arrive(1)
	_hurt(games[1], 1.0)
	await wait(0.4)
	host.rules.switch(&"health", false)
	await wait(0.6)
	equal([_level(host, games[1], &"hurt"), _level(games[1], games[1], &"down")], [0, 0], "cured")
	_hurt(games[1], 1.0)
	_put(games[1], ON_LAND + Vector3(1.2, 12.0, 0.0))
	await wait(1.5)
	equal(games[1].conditions.of(games[1].net.my_id()).current(), [] as Array[StringName], "and stays so")
