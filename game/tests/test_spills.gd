extends GameTestCase
## Smashed bottles and soaked decks, between whole games in one process.

const REAL_TIME := true


func _init() -> void:
	port = 31300


func after_each() -> void:
	await super.after_each()
	Tuning.reload()


func _ready_games(clients: int, aboard: bool = true) -> Array[Game]:
	var games: Array[Game] = await _start(clients, aboard)
	await wait(0.5)
	return games


func _slot(game: Game, kind: StringName) -> int:
	return game.items.pack().slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.kind == kind)


func _stand(game: Game, at: Vector3, yaw: float = 0.0) -> void:
	game.player.board(game.ships[1], at)
	game.player._facing = yaw


## Throws one to the planks just ahead, or as high as asked.
func _throw(game: Game, kind: StringName, pitch: float = -1.2) -> void:
	game.hands.choose(_slot(game, kind))
	game.player.camera.pitch = pitch
	await wait(0.3)
	game.throwing.throw()


## The sections this game sees something on.
func _soaked(game: Game) -> Array[StringName]:
	var found: Array[StringName] = []
	for i: int in DeckSections.of(game.ships[1].layout, Tuning.number("matter.deck_section")).size():
		if not game.conditions.on_thing(DeckSections.id(1, i)).current().is_empty():
			found.append(DeckSections.id(1, i))
	return found


func _on_me(game: Game, of: Game) -> int:
	return game.conditions.of(of.net.my_id()).level(&"slick")


func _stains(game: Game) -> int:
	return game.ships[1].find_children("Stain*", "MultiMeshInstance3D", false, false).size()


func test_a_smashed_bottle_soaks_the_deck_for_everyone_and_latecomers() -> void:
	var games: Array[Game] = await _ready_games(1)
	var client: Game = games[1]
	_stand(games[0], Vector3(1.2, 1.5, 4.5))
	_stand(client, Vector3(-1.2, 1.5, 1.5))
	await wait(0.4)
	await _throw(client, &"rum")
	await wait(0.6)
	equal(client.items.pack().total(&"rum"), 0, "the bottle is gone")
	equal(client.items.drops.size(), 0, "nothing to pick up")
	var spilled: Array[StringName] = _soaked(games[0])
	equal(spilled.size(), 1, "one section")
	var late: Game = _join(true, "Late")
	check(await until(func() -> bool: return late.player != null and late.items.pack() != null, 5.0), "joined")
	await wait(0.6)
	for game: Game in [client, late]:
		equal(_soaked(game), spilled, "everyone sees the same")
	for game: Game in [games[0], client, late]:
		check(_stains(game) > 0, "and it's drawn on the ship")


func test_walking_through_it_leaves_it_elsewhere_and_a_swim_cleans_you() -> void:
	var games: Array[Game] = await _ready_games(1)
	var client: Game = games[1]
	_stand(games[0], Vector3(1.2, 1.5, 4.5))
	_stand(client, Vector3(-1.2, 1.5, 1.5))
	await wait(0.4)
	await _throw(client, &"rum")
	await wait(0.6)
	var spilled: Array[StringName] = _soaked(games[0])
	_stand(client, Vector3(-1.2, 1.5, -0.3))
	await wait(1.0)
	equal(_on_me(games[0], client), 1, "it's on them")
	_stand(client, Vector3(1.2, 1.5, -5.0))
	await wait(1.0)
	check(_soaked(games[0]).size() > spilled.size(), "footprints where they went")
	client.player.place(Transform3D(Basis.IDENTITY, Vector3(300, -1, 300)))
	client.player.frozen = false
	await wait(1.0)
	equal(_on_me(games[0], client), 0, "washed off")


func test_putting_a_bottle_down_is_safe_and_the_sea_keeps_it_whole() -> void:
	var games: Array[Game] = await _ready_games(0)
	var host_game: Game = games[0]
	_stand(host_game, Vector3(-1.2, 1.5, 1.5))
	await wait(0.3)
	host_game.items.drop(ItemWorld.BACKPACK, _slot(host_game, &"rum"), 1)
	await wait(0.3)
	equal([host_game.items.drops.size(), _soaked(host_game).size()], [1, 0], "set down, not broken")
	host_game.items.pick_up(host_game.items.drops.keys()[0])
	await wait(0.3)
	host_game.player.place(Transform3D(Basis.IDENTITY, Vector3(300, -1, 300)))
	host_game.player.frozen = false
	await wait(0.5)
	await _throw(host_game, &"rum")
	await wait(0.8)
	check(host_game.items.drops.size() == 1 and host_game.items.drops.values()[0].afloat, "it floats")


func test_on_land_it_splashes_whoever_is_there() -> void:
	var games: Array[Game] = await _ready_games(1, false)
	var thrower: Game = games[0]
	var friend: Game = games[1]
	var spawn: Transform3D = thrower.ground.dock_spawn()
	thrower.player.place(spawn)
	friend.player.place(spawn.translated_local(Vector3(0, 0, -3.0)))
	thrower.player.frozen = false
	friend.player.frozen = false
	await wait(0.6)
	await _throw(thrower, &"rum", 0.0)
	await wait(0.6)
	check(_on_me(thrower, friend) > 0, "the friend is soaked")
	equal(_on_me(thrower, thrower), 0, "not the thrower")


func test_a_coconut_does_not_break() -> void:
	var games: Array[Game] = await _ready_games(0)
	var host_game: Game = games[0]
	_stand(host_game, Vector3(-1.2, 1.5, 1.5))
	await wait(0.3)
	await _throw(host_game, &"coconut")
	await wait(0.6)
	equal([host_game.items.pack().total(&"coconut"), host_game.items.drops.size()], [1, 1], "it lies there whole")


## A throw, a shot or a fall ends here too: in the air it hits a person, on the planks the deck.
func test_anything_that_lands_hard_can_break_it() -> void:
	var games: Array[Game] = await _ready_games(1)
	_stand(games[0], Vector3(1.2, 1.5, 4.5))
	_stand(games[1], Vector3(-1.2, 1.5, -4.0))
	await wait(0.4)
	games[0].items.break_open(&"rum", Vector3(-1.2, 2.7, -4.0), 1)
	await wait(0.6)
	check(_on_me(games[1], games[1]) > 0, "it hit them")
	games[0].items.break_open(&"rum", Vector3(1.2, 1.5, -0.3), 1)
	await wait(0.6)
	check(games[1].conditions.on_thing(games[0].decks.at(1, Vector3(1.2, 1.5, -0.3))).level(&"slick") > 0, "it hit the deck")
