extends TestCase
## The rules for conditions, with no game around them.

const GOOD := {"name": "Wet", "about": "Drip.", "seconds": 30, "most": 1, "look": "drips", "stats": {"walk": 0.9}}


func test_shipped_conditions_are_valid() -> void:
	equal(ConditionCatalog.check_text(FileAccess.get_file_as_string(ConditionCatalog.PATH)), "", "conditions.json")
	check(ConditionCatalog.kind(&"wet") != null, "wet")
	check(ConditionCatalog.kind(&"bored") == null, "unknown")


func test_mistakes_name_the_condition() -> void:
	var wrong: Dictionary[String, Array] = {
		" has no \"seconds\"": ["seconds", null],
		": \"seconds\" must be a number above 0": ["seconds", 0],
		": \"most\" must be a whole number, at least 1": ["most", 1.5],
		": there is no stat called \"wlak\"": ["stats", {"wlak": 1}],
		": there is no effect called \"dirps\"": ["look", "dirps"],
		": nothing can cause it called \"swiming\"": ["from", "swiming"],
		": \"lowers\": there is no condition called \"dunk\"": ["lowers", {"dunk": 1}],
		": \"lowers\" must take levels off other conditions": ["lowers", {"wet": 1}],
		" has an unknown setting called \"secnods\"": ["secnods", 1],
	}
	equal(ConditionCatalog.check_text(JSON.stringify({"wet": GOOD})), "", "a good one")
	for message: String in wrong:
		var bad: Dictionary = GOOD.duplicate()
		if wrong[message][1] == null:
			bad.erase(wrong[message][0])
		else:
			bad[wrong[message][0]] = wrong[message][1]
		equal(ConditionCatalog.check_text(JSON.stringify({"wet": bad})), "conditions.json: \"wet\"" + message, "message")


func test_levels_add_up_and_wear_off_one_at_a_time() -> void:
	var seconds: float = ConditionCatalog.kind(&"drunk").seconds
	var pirate: Conditions = Conditions.new()
	for i: int in 5:
		pirate.change(&"drunk", 1, 10.0)
	equal(pirate.level(&"drunk", 10.0), 3, "no more than the most")
	equal(pirate.level(&"drunk", 10.0 + seconds * 1.5), 2, "one gone")
	near(pirate.remaining(&"drunk", 10.0 + seconds * 1.5), seconds / 2.0, 0.001, "half way through the next")
	equal(pirate.level(&"drunk", 10.0 + seconds * 3.0), 0, "sober")
	pirate.change(&"drunk", 1, 10.0 + seconds * 9.0)
	equal(pirate.level(&"drunk", 10.0 + seconds * 9.0), 1, "starts afresh")


func test_taking_levels_away_keeps_the_time() -> void:
	var pirate: Conditions = Conditions.new()
	pirate.change(&"drunk", 2, 0.0)
	pirate.change(&"drunk", -1, 10.0)
	equal(pirate.level(&"drunk", 10.0), 1, "one less")
	near(pirate.remaining(&"drunk", 10.0), ConditionCatalog.kind(&"drunk").seconds - 10.0, 0.001, "no longer than before")
	pirate.change(&"drunk", -5, 11.0)
	equal(pirate.current(11.0), [] as Array[StringName], "never below nothing")


func test_getting_wet_sobers_you_once() -> void:
	var pirate: Conditions = Conditions.new()
	pirate.change(&"drunk", 3, 0.0)
	pirate.change(&"wet", 1, 1.0)
	equal(pirate.level(&"drunk", 1.0), 2, "a cold shock")
	pirate.change(&"wet", 1, 2.0)
	equal(pirate.level(&"drunk", 2.0), 2, "still wet is no new shock")


func test_stats_combine() -> void:
	var pirate: Conditions = Conditions.new()
	near(pirate.stat(&"walk", 0.0), 1.0, 0.0001, "nothing the matter")
	near(pirate.stat(&"stagger", 0.0), 0.0, 0.0001, "walks straight")
	pirate.change(&"wet", 1, 0.0)
	pirate.change(&"drunk", 2, 0.0)
	var wet: ConditionKind = ConditionCatalog.kind(&"wet")
	var drunk: ConditionKind = ConditionCatalog.kind(&"drunk")
	near(pirate.stat(&"walk", 0.0), wet.stats[&"walk"] * pow(drunk.stats[&"walk"], 2), 0.0001, "shares multiply")
	near(pirate.stat(&"stagger", 0.0), drunk.stats[&"stagger"] * 2.0, 0.0001, "amounts add up")


func test_survives_a_message() -> void:
	var pirate: Conditions = Conditions.new()
	pirate.change(&"drunk", 2, 5.0)
	var data: Dictionary = JSON.parse_string(JSON.stringify(pirate.to_data()))
	data["from_a_newer_game"] = [1, 99.0]
	equal(Conditions.from_data(data).to_data(), pirate.to_data(), "the same, without what isn't known")
