extends NetTestCase
## Robot players on the real islands.

const REAL_TIME := true


func _init() -> void:
	port = 29100


func test_island_robots_start_on_top_of_the_land() -> void:
	for role: String in ["island_a", "island_b"]:
		var world: World = World.new()
		var game: Game = Game.new(world)
		var robot: Robot = Robot.new()
		robot.game = game
		robot.role = role
		game.add_child(robot)
		add_game_branch(game)
		game.net.host(Transport.direct_host(port), role)
		port += 1
		check(await until(func() -> bool: return game.player != null and not game.player.frozen, 10.0), "%s started" % role)
		await wait(0.5)
		var at: Vector3 = game.player.motor.world_position()
		var land: int = world.terrain.height(floori(at.x), floori(at.z))
		check(at.y > land - 0.1, "%s is at %s, where the land is %d m high" % [role, at, land])
		equal(game.player.motor.mode, PlayerMotor.Mode.LAND, "%s is on land" % role)


func test_steering_robot_takes_the_wheel() -> void:
	var game: Game = Game.new()
	game.start_aboard = true
	var robot: Robot = Robot.new()
	robot.game = game
	robot.role = "steer"
	game.add_child(robot)
	add_game_branch(game)
	game.net.host(Transport.direct_host(port), "steer")
	var steering: bool = await until(func() -> bool: return game.player != null and game.player.is_steering(), 15.0)
	check(steering, "stands at %s, where the use key would do \"%s\"" % [
			game.player.motor.deck_position(), game.interaction.kind])
