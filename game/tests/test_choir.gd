extends TestCase
## Songs passed from heart to heart: the choir spreads, gets quieter and always ends.

const USUAL: Dictionary[StringName, float] = {&"on": 1.0, &"inside": 1.0, &"body": 1.0, &"heart": 1.0, &"contact": 1.0}


## A drunk at 0, then icebergs every 60 m, so each only hears its neighbors.
func _row(bergs: int) -> Things:
	var things: Things = Things.new()
	things.add(&"pirate/1", &"pirate").at = Vector3.ZERO
	for i: int in bergs:
		things.add(StringName("berg/%d" % i), &"iceberg").at = Vector3(50.0 + 60.0 * i, 0.0, 0.0)
	return things


func _run(things: Things, seconds: float) -> void:
	for i: int in int(seconds / 0.25):
		things.step(0.25, USUAL)


func _song(things: Things, id: StringName) -> float:
	return things.all[id].matter.liters[&"heart"].get(&"song", 0.0)


func test_a_drunk_is_hummed_back_and_the_choir_spreads_and_fades() -> void:
	var things: Things = _row(12)
	things.all[&"pirate/1"].matter.pour(&"inside", &"rum", 1.0)
	_run(things, 30.0)
	check(things.all[&"berg/0"].conditions.level(&"humming") > 0, "the near berg hums")
	check(things.all[&"berg/1"].conditions.level(&"humming") > 0, "and the next one joins in")
	check(things.all[&"pirate/1"].conditions.level(&"humming") > 0, "the drunk hears it back")
	equal(things.all[&"berg/11"].conditions.level(&"humming"), 0, "but not for ever")
	check(_song(things, &"berg/1") < _song(things, &"berg/0"), "quieter further on")
	_run(things, 300.0)
	for id: StringName in things.all:
		equal(things.all[id].conditions.current(), [] as Array[StringName], "%s is quiet again" % id)


func test_an_echo_is_quieter_than_the_singer() -> void:
	check(Tuning.number("matter.echo") > 0.0 and Tuning.number("matter.echo") < 1.0, "a share")
	var things: Things = _row(2)
	things.all[&"berg/0"].matter.pour(&"heart", &"song", 0.4)
	things.all[&"berg/0"].conditions = things.all[&"berg/0"].matter.conditions()
	things.step(10.0, {&"on": 0.0, &"inside": 0.0, &"body": 0.0, &"heart": 0.0, &"contact": 1.0})
	near(_song(things, &"berg/1"), 0.4 * Tuning.number("matter.echo"), 0.001, "however long it listens")


## However many there are, and however close, nobody is kept going by the others.
func test_a_huge_choir_ends() -> void:
	var things: Things = Things.new()
	for i: int in 60:
		things.add(StringName("berg/%d" % i), &"iceberg").at = Vector3(i % 8, 0.0, i / 8.0)
	things.all[&"berg/0"].matter.pour(&"heart", &"song", 10.0)
	_run(things, 2.0)
	check(things.all[&"berg/59"].conditions.level(&"humming") > 0, "everyone joins")
	_run(things, 40.0)
	for id: StringName in things.all:
		equal(things.all[id].conditions.current(), [] as Array[StringName], "%s stopped" % id)


## Made-up numbers, far louder and longer than anything shipped: the rule ends it, not the tuning.
func test_nothing_that_feeds_itself_goes_on_for_ever() -> void:
	var condition: ConditionKind = ConditionKind.new()
	condition.id = &"test_itch"
	condition.most = 3
	var gives: ConditionKind.GivesOff = ConditionKind.GivesOff.new()
	gives.substance = &"test_fleas"
	gives.to = &"heart"
	gives.liters = 1000.0
	gives.reach = 1000.0
	condition.gives_off.append(gives)
	var substance: SubstanceKind = SubstanceKind.new()
	substance.id = &"test_fleas"
	substance.lasts = {&"heart": 100.0}
	substance.gives = {&"heart": {condition.id: 3.0}}
	ConditionCatalog.kinds()[condition.id] = condition
	SubstanceCatalog.kinds()[substance.id] = substance
	var things: Things = Things.new()
	for i: int in 30:
		things.add(StringName("berg/%d" % i), &"iceberg").at = Vector3(i % 6, 0.0, i / 6.0)
	things.all[&"berg/0"].matter.pour(&"heart", substance.id, 1.0)
	things.all[&"berg/0"].conditions = things.all[&"berg/0"].matter.conditions()
	_run(things, 1.0)
	check(things.all[&"berg/29"].conditions.level(condition.id) > 0, "it catches")
	_run(things, 120.0)
	for id: StringName in things.all:
		equal(things.all[id].conditions.current(), [] as Array[StringName], "%s stopped" % id)
	ConditionCatalog.kinds().erase(condition.id)
	SubstanceCatalog.kinds().erase(substance.id)


func test_substances_that_set_each_other_off_are_a_mistake() -> void:
	var conditions: Array[ConditionKind] = []
	var substances: Array[SubstanceKind] = []
	for pair: Array in [[&"a", &"b"], [&"b", &"a"]]:
		var condition: ConditionKind = ConditionKind.new()
		condition.id = StringName("from_%s" % pair[0])
		var gives: ConditionKind.GivesOff = ConditionKind.GivesOff.new()
		gives.substance = pair[1]
		condition.gives_off.append(gives)
		conditions.append(condition)
		var substance: SubstanceKind = SubstanceKind.new()
		substance.id = pair[0]
		substance.gives = {&"heart": {condition.id: 1.0}}
		substances.append(substance)
	check(SubstanceCatalog.problem_with_rings(substances, conditions).contains("forever"), "a and b")
	conditions[1].gives_off.clear()
	equal(SubstanceCatalog.problem_with_rings(substances, conditions), "", "one way is fine")


func test_the_links_from_sea_props_to_things_are_checked() -> void:
	equal(SeaThings.check_text(FileAccess.get_file_as_string(SeaThings.PATH)), "", "prop_things.json")
	var wrong: Dictionary[String, Dictionary] = {
		"prop_things.json: \"iceberg_floe\" must have a thing and looks": {"iceberg_floe": {"thing": "iceberg"}},
		"prop_things.json: \"iceberg_floe\": there is no thing called \"icebreg\"": {"iceberg_floe": {"thing": "icebreg", "looks": 2}},
		"prop_things.json: \"iceberg_flow\": no sea has a prop called that": {"iceberg_flow": {"thing": "iceberg", "looks": 2}},
		"prop_things.json: \"iceberg_floe\": \"looks\" must be a number above 0": {"iceberg_floe": {"thing": "iceberg", "looks": 0}},
	}
	for message: String in wrong:
		equal(SeaThings.check_text(JSON.stringify(wrong[message])), message, "message")
