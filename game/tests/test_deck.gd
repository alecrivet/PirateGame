extends MotorTestCase
## Walking on a ship at full speed, turning, in waves.

const Mode = PlayerMotor.Mode
const SPAWN: StringName = &"spawn"


func _aboard(speed: float = 10.0, steer: float = 0.6) -> void:
	add_ship(speed, steer)
	motor.board(ship, ship.layout.points[SPAWN])
	await run(0.5)
	equal(motor.mode, Mode.ABOARD, "aboard")


func test_still_player_does_not_drift() -> void:
	await _aboard()
	var start: Vector3 = motor.deck_position()
	var worst: Array[float] = [0.0]
	await run(30.0, MoveInput.new(), 0.0, func() -> void:
		worst[0] = maxf(worst[0], motor.deck_position().distance_to(start)))
	check(worst[0] < 0.001, "drifted %f m" % worst[0])
	check(ship.state.position.length() > 20.0, "the ship really moved")


func test_walks_same_speed_in_every_direction() -> void:
	for direction: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0)]:
		if ship == null:
			await _aboard()
		motor.board(ship, Vector3(0, 1.5, 0.9))
		await run(0.2)
		await run(0.1, walk(direction))
		var from: Vector3 = motor.deck_position()
		await run(0.3, walk(direction))
		near(from.distance_to(motor.deck_position()) / 0.3, 4.0, 0.2, "toward %s" % direction)


func test_jump_lands_on_same_spot() -> void:
	await _aboard()
	var start: Vector3 = motor.deck_position()
	await run(1.5, jump())
	equal(motor.mode, Mode.ABOARD, "still aboard")
	check(motor.deck_position().distance_to(start) < 0.01, "landed %f m away" % motor.deck_position().distance_to(start))


func test_rail_stops_a_walker() -> void:
	await _aboard()
	motor.board(ship, Vector3(1.0, 1.5, -2.0))
	await run(2.0, walk(Vector2(1, 0)))
	equal(motor.mode, Mode.ABOARD, "still aboard")
	check(motor.deck_position().x < 2.25, "held by the rail at %f" % motor.deck_position().x)


func test_jump_off_keeps_momentum() -> void:
	await _aboard(10.0, 0.0)
	motor.board(ship, Vector3(1.6, 1.5, 0.0))
	await run(0.1)
	var seen: Array[Vector3] = []
	await run(1.5, jump(Vector2(1, 0)), 0.0, func() -> void:
		if motor.mode != Mode.ABOARD and seen.is_empty():
			seen.append(motor.velocity))
	check(not seen.is_empty(), "left the ship")
	if not seen.is_empty():
		near(-seen[0].z, 10.0, 0.3, "carries the ship's speed")
		check(seen[0].x > 3.0, "and its own: %s" % seen[0])


func test_falling_overboard_ends_in_the_water() -> void:
	await _aboard(10.0, 0.0)
	motor.board(ship, Vector3(1.6, 1.5, 0.0))
	await run(3.0, walk(Vector2(1, 0)))
	equal(motor.mode, Mode.SWIM, "swimming")


## Dragging the window or a slow disk can stop everything for a second.
func test_long_freeze_keeps_player_aboard() -> void:
	await _aboard()
	var start: Vector3 = motor.deck_position()
	time += 1.0
	ship.state.position += ship.state.forward() * 10.0
	ship.state.heading += 0.3
	ship.update_pose(time)
	await run(1.0)
	equal(motor.mode, Mode.ABOARD, "still aboard")
	check(motor.deck_position().distance_to(start) < 0.001, "same spot")


func test_swimmer_cannot_enter_hull() -> void:
	add_ship()
	motor.place(Vector3(6, -1, 0))
	await run(0.5)
	await run(4.0, walk(Vector2(-1, 0)))
	equal(motor.mode, Mode.SWIM, "swimming")
	var local: Vector3 = ship.pose().affine_inverse() * motor.world_position()
	check(local.x > 2.4, "stopped by the hull at %f" % local.x)


func test_ladder_leads_to_the_deck() -> void:
	add_ship()
	motor.place(ship.pose() * Vector3(0, -1.3, 8.2))
	await run(0.5)
	check(motor.can_climb(ship), "close enough")
	motor.climb(ship)
	equal(motor.mode, Mode.LADDER, "climbing")
	await run(3.0)
	equal(motor.mode, Mode.ABOARD, "on deck")
	near(motor.deck_position().y, 1.5, 0.02, "standing on it")


func test_ladder_is_out_of_reach_from_far_away() -> void:
	add_ship()
	motor.place(ship.pose() * Vector3(0, -1.3, 14))
	await run(0.2)
	check(not motor.can_climb(ship), "too far")
	motor.climb(ship)
	equal(motor.mode, Mode.SWIM, "nothing happened")


## A dock right beside the boarding gap, crossed both ways at many different moments of the waves.
func test_dock_crossing_never_falls_through() -> void:
	add_ship()
	block(Vector2(5.0, 0.0), Vector2(4.0, 10.0), 1.75, 0.5)
	for round: int in 100:
		time = round * 1.37
		ship.update_pose(time)
		motor.place(Vector3(4.5, 1.8, 0.0))
		await run(0.1)
		equal(motor.mode, Mode.LAND, "round %d starts on the dock" % round)
		await run(0.25, walk(Vector2(-1, 0)))
		await run(0.75, jump(Vector2(-1, 0)))
		await run(0.3)
		equal(motor.mode, Mode.ABOARD, "round %d: on deck" % round)
		near(motor.deck_position().y, 1.5, 0.02, "round %d: standing" % round)
		await run(0.25, walk(Vector2(1, 0)))
		await run(0.85, jump(Vector2(1, 0)))
		await run(0.3)
		equal(motor.mode, Mode.LAND, "round %d: back on the dock" % round)
		near(motor.world_position().y, 1.75, 0.03, "round %d: standing" % round)
		if not failures.is_empty():
			return
