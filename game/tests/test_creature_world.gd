extends NetTestCase
## Creatures in whole games talking to each other in one process, in a sea full of them.

const REAL_TIME := true
const SHARDS := 5
## Far enough apart that only one can reach the ship.
const SEA: String = """{"thick": {"name": "Thick", "patch_size": 200.0, "share": 1.0, "clear_of_dock": 60.0,
	"ship_pace": 1.0, "swim_pace": 1.0, "sight": 20.0, "light_depth": 10.0, "drift": ["sea_specks"], "colors": ["#000000", "#111111", "#222222", "#333333", "#444444"], "props": {},
	"creatures": {"%s": {"name": "Thing", "spacing": 100.0, "chance": 1.0, "depth": 3.0, "room": 3.0}}}}"""
## The two ends of the deck. A creature beside the first can't touch anyone at the second.
const NEAR_IT: Vector3 = Vector3(0.0, 1.5, -4.0)
const AWAY_FROM_IT: Vector3 = Vector3(0.0, 1.5, 6.0)

var host: Game
## The one beside the ship.
var home: SeaSpot


func _init() -> void:
	port = 29700 + 50 * int(Options.number("shard"))


func after_each() -> void:
	await super.after_each()
	await wait(0.1)


func _game(aboard: bool) -> Game:
	var land: FlatGround = FlatGround.new()
	var kind: StringName = CreatureCatalog.kinds().keys()[0]
	land.sea = SeaBiomes.new(3, Vector2(0.0, -40.0), land.is_land, SeaBiomeCatalog.parse(SEA % kind))
	var game: Game = Game.new(land)
	game.start_aboard = aboard
	add_game_branch(game)
	return game


## Parks the ship beside a creature, with the host still ashore.
func _start(clients: int) -> Array[Game]:
	host = _game(false)
	host.net.host(Transport.direct_host(port), "Host")
	check(await until(func() -> bool: return host.player != null, 5.0), "host started")
	home = _spot()
	host.ships[1].state.position = home.position + Vector2(10.0, 4.0)
	host.ships[1].state.heading = 0.0
	var games: Array[Game] = [host]
	for i: int in clients:
		games.append(await _join("Client%d" % i, AWAY_FROM_IT))
	return games


## One in deep water, well away from the islands.
func _spot() -> SeaSpot:
	var sea: SeaBiomes = host.ground.sea
	var spots: Array[SeaSpot] = sea.spots_near(sea.biomes()[0].creatures[0], Vector2(400.0, -200.0), 200.0)
	return spots.filter(func(spot: SeaSpot) -> bool: return sea.amount(&"thick", spot.position) == 1.0)[0]


func _join(title: String, spot: Vector3) -> Game:
	var game: Game = _game(true)
	game.net.join(Transport.direct_client("127.0.0.1", port), title)
	check(await until(func() -> bool: return game.player != null, 5.0), title + " started")
	game.player.board(game.ships[1], spot)
	return game


func _moved(game: Game) -> Creature:
	return game.creatures.moved.get(home.key())


func _has_leapt(game: Game) -> bool:
	return _moved(game) != null and _moved(game).flown(game.clock.render_time()) == 1.0


func test_everyone_sees_the_same_leap() -> void:
	var games: Array[Game] = await _start(1)
	var client: Game = games[1]
	client.player.board(client.ships[1], NEAR_IT)
	check(await until(func() -> bool: return _moved(client) != null, 5.0), "it noticed them")
	var seen: Creature = _moved(client)
	var truth: Creature = _moved(host)
	check(client.clock.render_time() < seen.start - 0.5, "the news is early enough to see it squat")
	equal([seen.from, seen.to, seen.start], [home.position, truth.to, truth.start], "the same leap")
	check(await until(func() -> bool: return client.clock.render_time() > seen.start + 0.5, 5.0), "it left")
	await client.drawn
	var time: float = client.clock.render_time()
	equal(truth.place(time), seen.place(time), "in the same place")
	var visual: CreatureVisual = client.creatures._shown[home.key()]
	check(visual.position.distance_to(truth.place(time)) < 0.3 and visual.position.y > 1.5, "drawn there, at %s" % visual.position)
	check(await until(func() -> bool: return _has_leapt(client), 5.0), "it landed")
	var ship: Ship = client.ships[1]
	check(ship.outside_distance(ship.pose().affine_inverse() * truth.place(time + 5.0)) >= 1.0, "clear of the ship")
	check(truth.to.x > host.ships[1].state.position.x, "on the far side")
	check(not host.creatures._shown.has(home.key()), "the host, far away, has no node for it")


func test_it_says_its_name_when_pointed_at() -> void:
	var games: Array[Game] = await _start(1)
	check(await until(func() -> bool: return games[1].creatures._shown.has(home.key()), 5.0), "in sight")
	var at: Vector3 = games[1].creatures._shown[home.key()].creature.place(games[1].clock.render_time())
	var from: Vector3 = at + Vector3(20.0, 12.0, 0.0)
	equal(games[1].pointing.look(from, from.direction_to(at)).title, home.rule.title, "its name")


func test_only_whoever_is_hit_is_shoved() -> void:
	var games: Array[Game] = await _start(2)
	games[1].player.board(games[1].ships[1], NEAR_IT)
	var highest: Dictionary[Game, float] = {}
	for game: Game in games:
		game.drawn.connect(func() -> void:
			highest[game] = maxf(highest.get(game, -INF), game.player.motor.velocity.y))
	check(await until(func() -> bool: return _has_leapt(host), 8.0), "it leapt")
	await wait(0.5)
	check(highest[games[1]] > 4.0, "the one in the way flew")
	check(highest[games[2]] < 1.0, "the one at the stern stayed put")
	check(highest[host] < 1.0, "so did the one ashore")
	var hit: int = games[1].net.my_id()
	for game: Game in games:
		check(not game.conditions.of(hit).current().is_empty(), "everyone sees what it left on them")
	check(games[1].conditions.of(games[2].net.my_id()).current().is_empty(), "and nothing on the one at the stern")


func test_the_host_can_switch_them_off() -> void:
	var games: Array[Game] = await _start(1)
	host.rules.switch(&"creatures", false)
	games[1].player.board(games[1].ships[1], NEAR_IT)
	await wait(3.0)
	check(host.creatures.moved.is_empty(), "nothing leaps")
	check(games[1].creatures._shown.is_empty(), "or is drawn")
	host.rules.switch(&"creatures", true)
	check(await until(func() -> bool: return _moved(games[1]) != null, 5.0), "until they are switched on again")


func test_one_that_leapt_before_a_pause_hits_nobody_after_it() -> void:
	var games: Array[Game] = await _start(1)
	games[1].player.board(games[1].ships[1], NEAR_IT)
	check(await until(func() -> bool: return _moved(host) != null, 5.0), "it noticed them")
	host.rules.switch(&"creatures", false)
	await wait(3.5)
	# Swimming right where it flew.
	var leapt: Creature = _moved(host)
	var spot: Vector2 = leapt.to + leapt.to.direction_to(leapt.from) * 2.0
	games[1].player.motor.place(Vector3(spot.x, -1.3, spot.y))
	await wait(0.5)
	var highest: Array[float] = [0.0]
	games[1].drawn.connect(func() -> void: highest[0] = maxf(highest[0], games[1].player.motor.velocity.y))
	host.rules.switch(&"creatures", true)
	await wait(0.5)
	check(highest[0] < 1.0, "nobody is thrown")


func test_someone_joining_later_sees_where_it_went() -> void:
	var games: Array[Game] = await _start(1)
	games[1].player.board(games[1].ships[1], NEAR_IT)
	check(await until(func() -> bool: return _has_leapt(host), 8.0), "it leapt")
	var late: Game = await _join("Late", AWAY_FROM_IT)
	check(await until(func() -> bool: return late.creatures._shown.has(home.key()), 5.0), "it's drawn")
	equal([_moved(late).from, _moved(late).to, _moved(late).start],
			[_moved(host).from, _moved(host).to, _moved(host).start], "the latest leap")
	await late.drawn
	var shown: Vector3 = late.creatures._shown[home.key()].position
	check(Vector2(shown.x, shown.z).distance_to(home.position) > 10.0, "not where the seed put it, but at %s" % shown)


func test_knocks_the_helmsman_off_the_wheel() -> void:
	var games: Array[Game] = await _start(1)
	var client: Game = games[1]
	var wheel: Vector3 = client.ships[1].layout.points[&"wheel"]
	host.ships[1].state.position = home.position + Vector2(10.0, -wheel.z)
	client.player.board(client.ships[1], wheel)
	await wait(0.4)
	client.use()
	check(await until(func() -> bool: return client.player.is_steering(), 3.0), "steering")
	check(await until(func() -> bool: return client.player.motor.velocity.y > 4.0, 8.0), "hit")
	# At that very moment, not only once they're out of reach. Something on deck may stop them close to it.
	check(not client.player.is_steering(), "let go")
	equal(host.ships[1].state.wheel_holder, 0, "the wheel is free")
	check(await until(func() -> bool:
		return client.player.motor.ship == null or client.player.motor.deck_position().distance_to(wheel) > 1.5, 2.0), "thrown clear")


func test_nonsense_is_ignored() -> void:
	await _start(0)
	for key: StringName in [&"", &"thick", &"thick/kraken/1,2", StringName("thick/%s/999,x" % home.rule.kind)]:
		host.creatures._leap(key, Vector2.ZERO, Vector2.ONE, 1.0)
	equal(host.creatures.moved.size(), 0, "nothing moved")


func test_forgets_everything_when_the_game_ends() -> void:
	var games: Array[Game] = await _start(1)
	games[1].player.board(games[1].ships[1], NEAR_IT)
	check(await until(func() -> bool: return _has_leapt(games[1]), 8.0), "it leapt")
	games[1].net.leave()
	check(games[1].creatures.moved.is_empty() and games[1].creatures._shown.is_empty(), "all cleared")
