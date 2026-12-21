extends MotorTestCase

const Mode = PlayerMotor.Mode


func _flat_ground() -> void:
	block(Vector2.ZERO, Vector2(200, 200), 3.0)
	motor.place(Vector3(0, 3.05, 0))
	await run(0.3)


func _speed_of(input: MoveInput) -> float:
	await run(0.5, input)
	var from: Vector3 = motor.world_position()
	await run(1.0, input)
	return from.distance_to(motor.world_position())


func test_walks_and_runs_at_the_set_speeds() -> void:
	await _flat_ground()
	near(await _speed_of(walk()), 4.0, 0.2, "walking")
	near(await _speed_of(walk(Vector2(0, -1), true)), 7.0, 0.35, "running")


func test_diagonal_is_not_faster() -> void:
	await _flat_ground()
	near(await _speed_of(walk(Vector2(1, -1))), 4.0, 0.2, "diagonal")


func test_yaw_turns_the_direction() -> void:
	await _flat_ground()
	await run(1.0, walk(), -PI / 2.0)
	check(motor.world_position().x > 3.0, "looking right walks to +X: %s" % motor.world_position())


func test_stops_when_input_stops() -> void:
	await _flat_ground()
	await run(1.0, walk())
	await run(0.3)
	near(motor.velocity.length(), 0.0, 0.01, "speed")


func _jump_at_wall(height: float) -> float:
	await _flat_ground()
	block(Vector2(0, -12), Vector2(20, 20), 3.0 + height)
	await run(0.3, walk())
	await run(1.5, jump(Vector2(0, -1)))
	return motor.world_position().y - 3.0


func test_jump_clears_one_block() -> void:
	near(await _jump_at_wall(1.0), 1.0, 0.05, "standing on it")


func test_jump_does_not_clear_two_blocks() -> void:
	near(await _jump_at_wall(2.0), 0.0, 0.05, "still below")


func test_walking_does_not_climb_a_block() -> void:
	await _flat_ground()
	block(Vector2(0, -12), Vector2(20, 20), 4.0)
	await run(1.5, walk())
	near(motor.world_position().y, 3.0, 0.05, "still below")


func test_no_jumping_in_mid_air() -> void:
	await _flat_ground()
	var highest: float = 0.0
	for i: int in 6:
		await run(0.15, jump())
		highest = maxf(highest, motor.world_position().y - 3.0)
	check(highest < 1.35, "rose %f" % highest)


func test_shore_to_sea_and_back() -> void:
	block(Vector2(0, 20), Vector2(40, 40), 1.0)
	block(Vector2(0, -50), Vector2(40, 100), -8.0)
	motor.place(Vector3(0, 1.05, 3))
	await run(0.3)
	equal(motor.mode, Mode.LAND, "starts on land")
	await run(3.0, walk())
	equal(motor.mode, Mode.SWIM, "walked into the sea")
	await run(2.0)
	var water: float = WaveField.height(Vector2(motor.world_position().x, motor.world_position().z), time)
	near(motor.world_position().y + 1.3, water, 0.15, "floats with the head out")


func test_swims_at_the_set_speed_and_walks_out_on_a_beach() -> void:
	# Beach steps, half a meter each.
	for i: int in 8:
		block(Vector2(0, 10.0 + i * 2.0), Vector2(20, 2), -2.0 + i * 0.5)
	block(Vector2(0, -20), Vector2(20, 58), -2.0)
	motor.place(Vector3(0, -1.0, -20))
	await run(1.0)
	equal(motor.mode, Mode.SWIM, "swimming")
	near(await _speed_of(walk(Vector2(0, 1))), 3.0, 0.2, "swim speed")
	for i: int in 30:
		await run(0.5, jump(Vector2(0, 1)))
	equal(motor.mode, Mode.LAND, "walked out")
	check(motor.world_position().y > 0.4, "on the beach: %s" % motor.world_position())
