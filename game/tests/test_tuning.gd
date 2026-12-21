extends TestCase


func after_each() -> void:
	Tuning.reload()


func test_reads_a_number_from_its_file() -> void:
	equal(Tuning.number("ship.max_speed"), 10.0, "ship.max_speed")


func test_unknown_key_names_file_and_key() -> void:
	equal(Tuning.problem("ship.wings"), "ship.json has no number called \"wings\"", "message")


func test_unknown_file_is_named() -> void:
	equal(Tuning.problem("dragon.size"), "There is no data file called dragon.json", "message")


func test_wrong_type_names_file_and_key() -> void:
	var problem: String = Tuning.check_text("ship.json", "{\"max_speed\": \"fast\"}")
	equal(problem, "ship.json: \"max_speed\" must be a number", "message")


func test_broken_json_names_file_and_line() -> void:
	var problem: String = Tuning.check_text("ship.json", "{\n\"max_speed\": }")
	check(problem.begins_with("ship.json is not valid JSON (line 2"), "got: " + problem)


func test_every_shipped_file_is_valid() -> void:
	for file: String in ["ship.json", "player.json", "world.json"]:
		equal(Tuning.check_text(file, FileAccess.get_file_as_string("res://data/" + file)), "", file)


func test_override_changes_this_run_only() -> void:
	Tuning.override("ship.max_speed", 5.0)
	equal(Tuning.number("ship.max_speed"), 5.0, "overridden")
	Tuning.reload()
	equal(Tuning.number("ship.max_speed"), 10.0, "after reload")
