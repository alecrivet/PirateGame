extends TestCase
## The Godot half of the simulator. tools/test_simulate.py tests the command around it.

const TOY: GDScript = preload("res://sim/toy_scenario.gd")


## Never finishes, even though it says it arrived.
class Endless extends Scenario:
	func step(_delta: float) -> bool:
		return true

	func report() -> Dictionary:
		return {"arrived": true}


## Reports what it found, then leaves a mess for the next run.
class Messy extends Scenario:
	func run(_run_seed: int, _options: Dictionary) -> Dictionary:
		var found: Dictionary = {"arrived": true, "speed": Tuning.number("ship.max_speed"), "roll": randi()}
		Tuning.override("ship.max_speed", 1.0)
		return found


## Finishes, but not where it was meant to.
class Sunk extends Scenario:
	func step(_delta: float) -> bool:
		return false

	func report() -> Dictionary:
		return {"arrived": false}


func after_each() -> void:
	Tuning.reload()


func test_same_seed_and_options_give_identical_results() -> void:
	var options: Dictionary = {"ship.max_speed": 7.0}
	equal(SimMain.run_once(TOY, 3, options), SimMain.run_once(TOY, 3, options), "seed 3 twice")


func test_different_seeds_differ() -> void:
	var first: Dictionary = SimMain.run_once(TOY, 1, {})
	var second: Dictionary = SimMain.run_once(TOY, 2, {})
	check(first["seconds"] != second["seconds"], "both took %s s" % first["seconds"])


func test_options_change_the_result_through_tuning() -> void:
	var normal: float = SimMain.run_once(TOY, 1, {})["seconds"]
	var slow: float = SimMain.run_once(TOY, 1, {"ship.max_speed": 5.0})["seconds"]
	near(slow / normal, 2.0, 0.1, "times longer at half speed")


func test_a_run_leaves_nothing_behind_for_the_next() -> void:
	var first: Dictionary = SimMain.run_once(Messy, 1, {"ship.max_speed": 5.0})
	SimMain.run_once(Messy, 2, {})
	equal(first["speed"], 5.0, "overridden speed")
	equal(SimMain.run_once(Messy, 1, {"ship.max_speed": 5.0}), first, "same run after others")
	equal(SimMain.run_once(Messy, 1, {})["speed"], 10.0, "speed with no options")


func test_endless_run_is_stopped_at_600_seconds() -> void:
	equal(SimMain.run_once(Endless, 1, {}), {"seconds": 600.0, "arrived": false}, "result")


func test_scenario_can_finish_without_arriving() -> void:
	equal(SimMain.run_once(Sunk, 1, {})["arrived"], false, "arrived")


func test_parses_options() -> void:
	var options: Dictionary[String, float] = {}
	equal(SimMain.parse_options("", options), "", "nothing set")
	equal(options.size(), 0, "nothing set")
	equal(SimMain.parse_options("ship.max_speed=5,world.island_distance=-2.5", options), "", "two set")
	equal(options["ship.max_speed"], 5.0, "first")
	equal(options["world.island_distance"], -2.5, "second")


func test_bad_options_are_explained() -> void:
	var options: Dictionary[String, float] = {}
	equal(SimMain.parse_options("ship.wings=2", options),
			"ship.json has no number called \"wings\"", "unknown key")
	equal(SimMain.parse_options("dragon.size=2", options),
			"There is no data file called dragon.json", "unknown file")
	for text: String in ["ship.max_speed", "ship.max_speed=", "ship.max_speed=fast"]:
		equal(SimMain.parse_options(text, options),
				"--set needs data.key=number, not \"%s\"" % text, text)


func test_unusable_results_are_explained() -> void:
	equal(SimMain.problem_with({"arrived": true, "seconds": 4.5, "hits": 2, "end": "dock"}), "", "good")
	equal(SimMain.problem_with({"seconds": 4.5}), "\"arrived\" must be true or false", "no arrived")
	for value: Variant in [Vector2.ONE, [1], {"a": 1}, null, NAN, INF]:
		equal(SimMain.problem_with({"arrived": true, "x": value}),
				"\"x\" must be a plain number, true, false or text, not %s" % [value], str(value))
