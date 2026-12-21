extends MotorTestCase
## Being thrown by something that hits you.

const Mode = PlayerMotor.Mode
## As strong as the real thing, and level with the ship's side.
const ACROSS: Vector3 = Vector3(7.4, 7.4, 0.0)


func test_ashore() -> void:
	block(Vector2.ZERO, Vector2(200, 200), 3.0)
	motor.place(Vector3(0, 3.05, 0))
	await run(0.3)
	motor.shove(ACROSS)
	var highest: Array[float] = [0.0]
	await run(1.5, MoveInput.new(), 0.0, func() -> void: highest[0] = maxf(highest[0], motor.world_position().y))
	check(highest[0] > 4.0, "thrown up, to %f" % highest[0])
	check(motor.world_position().x > 3.0, "and along, to %s" % motor.world_position())
	near(motor.velocity.length(), 0.0, 0.01, "then stands again")


func test_swimming() -> void:
	motor.place(Vector3(0, -1.3, 0))
	await run(1.0)
	equal(motor.mode, Mode.SWIM, "swimming")
	var before: Vector3 = motor.world_position()
	motor.shove(ACROSS)
	var highest: Array[float] = [-INF]
	await run(2.0, MoveInput.new(), 0.0, func() -> void: highest[0] = maxf(highest[0], motor.world_position().y))
	check(highest[0] > before.y + 1.0, "out of the water, to %f" % highest[0])
	check(motor.world_position().x > before.x + 2.0, "and along, to %s" % motor.world_position())
	equal(motor.mode, Mode.SWIM, "still swimming")


## The way to the ship's right, out in the world.
func _to_starboard() -> Vector3:
	return ship.facing() * ACROSS


func test_overboard_from_a_moving_ship() -> void:
	add_ship(8.0)
	ship.state.heading = 2.0
	ship.update_pose(time)
	motor.board(ship, Vector3(0.0, 1.5, -2.0))
	await run(0.5)
	motor.shove(_to_starboard())
	near(motor.velocity.x, ACROSS.x, 0.001, "relative to the ship")
	await run(2.0)
	equal(motor.mode, Mode.SWIM, "over the rail and into the sea")


func test_stays_aboard_when_thrown_along_the_deck() -> void:
	add_ship(8.0)
	motor.board(ship, Vector3(1.4, 1.5, 0.0))
	await run(0.5)
	motor.shove(Vector3(0.0, 7.4, 7.4))
	await run(1.5)
	equal(motor.mode, Mode.ABOARD, "still on deck")
	check(motor.deck_position().z > 2.0, "thrown to %s" % motor.deck_position())


func test_off_the_ladder() -> void:
	add_ship()
	motor.place(ship.pose() * (ship.layout.points[&"ladder_bottom"] + Vector3(0.0, 0.0, 0.5)))
	await run(0.2)
	motor.climb(ship)
	equal(motor.mode, Mode.LADDER, "climbing")
	motor.shove(ship.facing() * Vector3(0.0, 7.4, 7.4))
	await run(1.5)
	equal(motor.mode, Mode.SWIM, "back in the sea")
