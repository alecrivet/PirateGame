extends GameTestCase
## The host changing the rules while others play. Tuning is shared by the whole process here, so what
## reached whom is read from each game's own LiveRules.

const REAL_TIME := true
const SHARDS := 2


func _init() -> void:
	port = 30800 + 50 * int(Options.number("shard"))


func after_each() -> void:
	await super.after_each()
	Tuning.reload()


func test_changes_reach_everyone_and_latecomers() -> void:
	var games: Array[Game] = await _start(1)
	host.rules.turn("player.jump_height", 5.0)
	host.rules.turn("ship.max_speed", 9999.0)
	host.rules.switch(&"conditions", false)
	await wait(0.2)
	games.append(_join(true, "Late"))
	check(await until(func() -> bool: return games[2].player != null, 5.0), "a late friend")
	await wait(0.3)
	for game: Game in games:
		equal(game.rules.dials, {"player.jump_height": 5.0, "ship.max_speed": 40.0} as Dictionary[String, float], "within the limits")
		equal(game.net.features.on(&"conditions"), false, "switched off")
	games[1].rules.turn("player.gravity", 2.0)
	games[1].rules.switch(&"conditions", true)
	await wait(0.2)
	equal([host.rules.dials.size(), games[1].net.features.on(&"conditions")], [2, false], "only the host decides")
	host.rules.back_to_usual()
	await wait(0.2)
	for game: Game in games:
		equal([game.rules.dials.size(), game.net.features.on(&"conditions")], [0, true], "back to normal")
	near(Tuning.number("ship.max_speed"), Tuning.usual("ship.max_speed"), 0.0001, "the number too")


func test_switching_off_sobers_everyone() -> void:
	await _start(1)
	host.conditions.pour(ConditionWorld.player(1), &"inside", {&"rum": 1.0})
	await wait(0.2)
	check(host.player.stagger > 0.0, "drunk")
	host.rules.switch(&"conditions", false)
	await wait(0.2)
	equal(host.player.stagger, 0.0, "walks straight at once")
	check(not host.player.visual.has_node("RumBubbles"), "and doesn't look drunk")


func test_a_jump_changes_at_once() -> void:
	await _start(0)
	await wait(0.3)
	var usual: float = await _jump()
	host.rules.turn("player.jump_height", 4.0)
	near(await _jump(), 4.0, 0.25, "higher, with the same player")
	near(usual, Tuning.usual("player.jump_height"), 0.15, "as before")
	host.net.leave()
	near(Tuning.number("player.jump_height"), Tuning.usual("player.jump_height"), 0.0001, "over with the game")


func test_switches_are_over_with_the_game_too() -> void:
	await _start(0)
	host.rules.switch(&"conditions", false)
	host.net.leave()
	equal(host.net.features.on(&"conditions"), true, "the next game starts as usual")


func test_shipped_dials_are_valid() -> void:
	equal(Dials.check_text(FileAccess.get_file_as_string(Dials.PATH)), "", "dials.json")
	equal(Dials.check_text('{"ship.wings": {"name": "Wings", "least": 0, "most": 1, "step": 1}}'),
			"dials.json: \"ship.wings\": ship.json has no number called \"wings\"", "an unknown number")
	equal(Dials.check_text('{"ship.max_speed": {"name": "Speed", "least": 0, "most": 1, "step": 1}}'),
			"dials.json: \"ship.max_speed\": its usual value must be between \"least\" and \"most\"", "limits")


## How high the player gets, on a ship at anchor.
func _jump() -> float:
	var motor: PlayerMotor = host.player.motor
	var from: float = motor.deck_position().y
	var top: Array[float] = [0.0]
	var input: MoveInput = MoveInput.new()
	input.jump = true
	host.player.read_input = func() -> MoveInput: return input
	await wait(0.1)
	input.jump = false
	await until(func() -> bool:
		top[0] = maxf(top[0], motor.position.y - motor.ship.deck.position.y - from if motor.ship != null else 0.0)
		return motor.is_on_floor(), 4.0)
	return top[0]
