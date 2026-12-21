extends NetTestCase
## Guns fired between whole games talking to each other in one process, on flat ground.

const REAL_TIME := true
const SHARDS := 4
const SHIP := Game.SLOOP

var host: Game
var friend: Game


func _init() -> void:
	port = 31000 + 50 * int(Options.number("shard"))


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


## Puts a gun into someone's backpack, and then in their hands.
func _arm(game: Game, kind: StringName) -> void:
	var pack: Storage = host.items.pack_of(game.net.my_id())
	pack.add(ItemStack.new(kind, 1))
	host.items._share(game.net.my_id(), [ItemWorld.BACKPACK])
	var slot: int = pack.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.kind == kind)
	game.hands.choose(slot)
	await wait(0.25)
	equal(game.hands.held_by(game.net.my_id()), kind, "in hand")


func _stand(game: Game, at: Vector3) -> void:
	game.player.board(game.ships[SHIP], at)


## The two face each other on deck, the shooter looking to the bow.
func _face_off(shooter: Game, target: Game, apart: float) -> void:
	_stand(shooter, Vector3(-1.4, 1.5, 0.5 + apart))
	_stand(target, Vector3(-1.4, 1.5, 0.5))
	shooter.player.camera.pitch = 0.0
	await wait(0.6)


func test_the_blast_throws_both_of_them() -> void:
	await _start(true)
	await _arm(friend, &"blunderbuss")
	await _face_off(friend, host, 2.5)
	var shots: Array = [0, 0]
	host.guns.fired.connect(func(_a: int, _b: GunKind, _c: Vector3, _d: Vector3) -> void: shots[0] += 1)
	friend.guns.fired.connect(func(_a: int, _b: GunKind, _c: Vector3, _d: Vector3) -> void: shots[1] += 1)
	var stood: Array[float] = [friend.player.motor.deck_position().z, host.player.motor.deck_position().z]
	friend.guns.pull_trigger()
	friend.guns.pull_trigger()
	check(await until(func() -> bool: return host.player.motor.velocity.length() > 5.0, 1.0), "the target is thrown")
	await wait(0.4)
	equal(shots, [1, 1], "one shot, seen by both")
	check(friend.player.motor.world_position().distance_to(host.player.motor.world_position()) > 4.0, "they're farther apart")
	check(friend.guns.loaded() < 0.5, "reloading")
	check(stood[0] != friend.player.motor.deck_position().z, "the shooter was kicked back")
	friend.guns._fire.rpc_id(1, &"blunderbuss", Vector3.FORWARD)
	await wait(0.2)
	equal(shots[0], 1, "the host doesn't let anyone skip reloading")


func test_out_of_range_nothing_happens() -> void:
	await _start(false)
	await _arm(friend, &"blunderbuss")
	friend.player.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -1)))
	host.player.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -14.5)))
	friend.player.camera.pitch = 0.0
	await wait(0.6)
	friend.guns.pull_trigger()
	await wait(0.4)
	check(host.player.motor.velocity.length() < 0.5, "13 m is too far")
	equal(host.guns.flying().size(), 0, "nothing is left in the air")


func test_grenades_burst_in_the_same_place_for_everyone() -> void:
	await _start(true)
	await _arm(friend, &"grenade_launcher")
	await _face_off(friend, host, 3.0)
	var at: Array[Vector3] = []
	for game: Game in [host, friend]:
		game.guns.burst.connect(func(_k: GunKind, where: Vector3) -> void: at.append(where))
	host.player.motor.velocity = Vector3.ZERO
	# Straight down, so it hops on the deck beside them.
	friend.player.camera.pitch = -1.3
	await wait(0.2)
	friend.guns.pull_trigger()
	await wait(0.3)
	equal(friend.guns.flying().size(), 1, "it's in the air for the one who fired")
	check(await until(func() -> bool: return at.size() == 2, 4.0), "it bursts for both")
	if at.size() == 2:
		near(at[0].distance_to(at[1]), 0.0, 0.01, "in the same place")
	check(await until(func() -> bool: return friend.player.motor.velocity.length() > 5.0, 0.6), "whoever is near flies")
	equal(friend.guns.flying().size(), 0, "and it's gone")


func test_shots_do_not_go_through_the_ship() -> void:
	await _start(true)
	var pose: Transform3D = host.ships[SHIP].pose()
	var hit: Impact = host.guns.trace(pose * Vector3(-1.4, 3.0, 0.5), pose * Vector3(-1.4, -3.0, 0.5))
	check(hit != null and absf((pose.affine_inverse() * hit.position).y - 1.5) < 0.1, "lands on the deck")
	hit = host.guns.trace(Vector3(200, 5, 200), Vector3(200, -5, 200))
	check(hit != null and absf(hit.position.y) < 1.0 and hit.normal == Vector3.UP, "and the sea stops them too")


func test_nobody_fires_what_they_do_not_hold() -> void:
	await _start(true)
	var shots: Array = [0]
	host.guns.fired.connect(func(_a: int, _b: GunKind, _c: Vector3, _d: Vector3) -> void: shots[0] += 1)
	friend.guns._fire.rpc_id(1, &"blunderbuss", Vector3.FORWARD)
	await wait(0.2)
	equal(shots[0], 0, "not without a gun")
	await _arm(friend, &"blunderbuss")
	for aim: Vector3 in [Vector3.ZERO, Vector3(NAN, 0, 0), Vector3(INF, 0, 0)]:
		friend.guns._fire.rpc_id(1, &"blunderbuss", aim)
	await wait(0.2)
	equal(shots[0], 0, "not without a direction")
	# The wheel is freed again unless its holder stands there.
	friend.player.board(friend.ships[SHIP], friend.ships[SHIP].layout.points[&"wheel"])
	await wait(0.4)
	host.ships[SHIP].state.wheel_holder = friend.net.my_id()
	friend.guns._fire.rpc_id(1, &"blunderbuss", Vector3.FORWARD)
	await wait(0.2)
	equal(shots[0], 0, "not at the wheel")


func test_switched_off_nobody_fires() -> void:
	await _start(true)
	await _arm(friend, &"blunderbuss")
	for game: Game in [host, friend]:
		game.net.features.override(&"guns", false)
	var shots: Array = [0]
	host.guns.fired.connect(func(_a: int, _b: GunKind, _c: Vector3, _d: Vector3) -> void: shots[0] += 1)
	friend.guns.pull_trigger()
	friend.guns._fire.rpc_id(1, &"blunderbuss", Vector3.FORWARD)
	await wait(0.3)
	equal(shots[0], 0, "the host refuses")
	equal(friend.guns.own_gun(), null, "and there's no crosshair")


func test_everyone_sees_what_is_in_your_hands() -> void:
	await _start(true)
	await _arm(host, &"blunderbuss")
	equal(friend.hands.held_by(1), &"blunderbuss", "the friend sees it")
	check(friend.visual_of(1)._item != null, "and it's drawn")
	var late: Game = _join(true)
	check(await until(func() -> bool: return late.player != null, 5.0), "a latecomer arrives")
	await wait(0.3)
	equal(late.hands.held_by(1), &"blunderbuss", "the latecomer sees it too")
	check(late.visual_of(1)._item != null, "drawn there as well")
	var slot: int = host.items.pack().slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.kind == &"blunderbuss")
	host.items.drop(ItemWorld.BACKPACK, slot, 1)
	await wait(0.3)
	equal([friend.hands.held_by(1), friend.visual_of(1)._item], [&"", null], "dropped, so the hands are empty")
