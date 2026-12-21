extends TestCase


func _player(i: int) -> PlayerState:
	var state: PlayerState = PlayerState.new()
	state.id = 2147483000 + i
	state.time = 86400.123 + i
	state.mode = PlayerMotor.Mode.SWIM
	state.ship_id = -1 if i % 2 == 0 else 3
	state.position = Vector3(1234.567 + i, -3.21, -3999.123)
	state.yaw = -3.0 + i * 0.6
	state.speed = 6.98
	state.airborne = i % 3 == 0
	return state


func _ship(i: int) -> ShipState:
	var state: ShipState = ShipState.new()
	state.id = i
	state.time = 86400.123
	state.position = Vector2(-1234.567, 3999.12)
	state.heading = 12.5
	state.speed = 9.87
	state.rudder = -0.5
	state.sail = 0.75
	state.anchored = i % 2 == 0
	state.aground = i % 2 == 1
	state.wheel_holder = 2147483001
	return state


func test_ten_players_and_a_ship_survive_the_trip() -> void:
	var players: Array[PlayerState] = []
	for i: int in 10:
		players.append(_player(i))
	var bytes: PackedByteArray = StateCodec.pack(players, [_ship(1), _ship(2)])
	check(bytes.size() <= 600, "%d bytes" % bytes.size())
	var world: WorldState = StateCodec.unpack(bytes)
	check(world != null and world.players.size() == 10 and world.ships.size() == 2, "all there")
	for i: int in 10:
		var got: PlayerState = world.players[i]
		var sent: PlayerState = players[i]
		equal(got.id, sent.id, "id")
		near(got.time, sent.time, 0.0001, "time")
		equal(got.mode, sent.mode, "mode")
		equal(got.ship_id, sent.ship_id, "ship")
		check(got.position.distance_to(sent.position) < 0.001, "position")
		check(absf(angle_difference(got.yaw, sent.yaw)) < deg_to_rad(0.5), "yaw")
		near(got.speed, sent.speed, 0.05, "speed")
		equal(got.airborne, sent.airborne, "airborne")
	var ship: ShipState = world.ships[0]
	check(ship.position.distance_to(_ship(1).position) < 0.001, "ship position")
	near(ship.heading, 12.5, 0.0001, "heading")
	near(ship.speed, 9.87, 0.001, "ship speed")
	near(ship.rudder, -0.5, 0.01, "rudder")
	near(ship.sail, 0.75, 0.01, "sail")
	check(ship.aground and not ship.anchored, "flags")
	equal(ship.wheel_holder, 2147483001, "holder")


func test_cut_off_messages_are_dropped() -> void:
	var bytes: PackedByteArray = StateCodec.pack([_player(1)], [_ship(1)])
	for length: int in bytes.size():
		check(StateCodec.unpack(bytes.slice(0, length)) == null, "first %d bytes" % length)


func test_random_bytes_do_no_harm() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 5
	for i: int in 2000:
		var junk: PackedByteArray = []
		for j: int in random.randi_range(0, 90):
			junk.append(random.randi_range(0, 255))
		StateCodec.unpack(junk)
	check(true, "no crash")


func test_impossible_numbers_are_dropped() -> void:
	var broken: PlayerState = _player(1)
	broken.position.x = NAN
	check(StateCodec.unpack(StateCodec.pack([broken], [])) == null, "not a number")
	broken.position.x = INF
	check(StateCodec.unpack(StateCodec.pack([broken], [])) == null, "endless")
