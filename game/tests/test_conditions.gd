extends TestCase
## Substances on and in things, and the conditions that follow, with no game around them.

const SHARDS := 4
const CONDITION := {"name": "Wet", "about": "Drip.", "most": 1, "look": "drips", "stats": {"walk": 0.9}}
const SUBSTANCE := {"on": {"lasts": 10, "gives": {"wet": 1}}}
const BOTTLE: float = 0.33
const USUAL: Dictionary[StringName, float] = {&"on": 1.0, &"inside": 1.0, &"body": 1.0, &"heart": 1.0, &"contact": 1.0}


func _drinker(bottles: int, belly: float = 1.2) -> Matter:
	var kind: ThingKind = ThingKind.new()
	kind.room = {&"on": 1.0, &"inside": belly}
	var drinker: Matter = Matter.new(kind)
	for i: int in bottles:
		drinker.pour(&"inside", &"rum", BOTTLE)
	return drinker


## Seconds until it no longer has this condition.
func _lasts(thing: Matter, id: StringName) -> float:
	var time: float = 0.0
	while thing.conditions().level(id) > 0 and time < 1000.0:
		thing.step(0.25, USUAL, thing.conditions())
		time += 0.25
	return time


func test_shipped_data_is_valid() -> void:
	equal(ConditionCatalog.check_text(FileAccess.get_file_as_string(ConditionCatalog.PATH)), "", "conditions.json")
	equal(SubstanceCatalog.check_text(FileAccess.get_file_as_string(SubstanceCatalog.PATH)), "", "substances.json")
	equal(ThingCatalog.check_text(FileAccess.get_file_as_string(ThingCatalog.PATH)), "", "things.json")
	equal(SubstanceCatalog.problem_with_gives_off(ConditionCatalog.kinds().values()), "", "what conditions give off")
	check(ConditionCatalog.kind(&"bored") == null and SubstanceCatalog.kind(&"gravy") == null, "unknown")


func test_every_condition_can_happen() -> void:
	var given: Dictionary = {}
	for kind: SubstanceKind in SubstanceCatalog.kinds().values():
		for place: StringName in kind.gives:
			given.merge(kind.gives[place])
	for id: StringName in ConditionCatalog.kinds():
		check(given.has(id), "no substance gives %s" % id)


func test_mistakes_name_the_condition() -> void:
	_check_mistakes(ConditionCatalog.check_text, "conditions.json", CONDITION, {
		" has no \"look\"": ["look", null],
		": \"most\" must be a whole number, at least 1": ["most", 1.5],
		": there is no stat called \"wlak\"": ["stats", {"wlak": 1}],
		": there is no effect called \"dirps\"": ["look", "dirps"],
		" has an unknown setting called \"secnods\"": ["secnods", 1],
		": \"gives_off\" must be a list, each with a substance, to, liters and reach": ["gives_off", [{"substance": "cheer"}]],
		": \"liters\" must be a number above 0": ["gives_off", [{"substance": "cheer", "to": "heart", "liters": 0, "reach": 1}]],
	})


func test_mistakes_name_the_substance() -> void:
	_check_mistakes(SubstanceCatalog.check_text, "substances.json", SUBSTANCE, {
		" can't be anywhere": ["on", null],
		": there is no place called \"nose\"": ["nose", {}],
		": \"on\": \"lasts\" must be a number of seconds above 0": ["on", {"lasts": 0, "gives": {}}],
		": \"on\": there is no condition called \"dunk\"": ["on", {"lasts": 1, "gives": {"dunk": 1}}],
		": it can't come from \"swiming\"": ["from", {"swiming": "on"}],
		": it can't go to \"heart\"": ["from", {"swimming": "heart"}],
	})


func _check_mistakes(checker: Callable, file: String, good: Dictionary, wrong: Dictionary) -> void:
	equal(checker.call(JSON.stringify({"x": good})), "", "a good one")
	for message: String in wrong:
		var bad: Dictionary = good.duplicate()
		if wrong[message][1] == null:
			bad.erase(wrong[message][0])
		else:
			bad[wrong[message][0]] = wrong[message][1]
		equal(checker.call(JSON.stringify({"x": bad})), "%s: \"x\"%s" % [file, message], "message")


func test_each_bottle_is_a_level_and_they_wear_off_one_at_a_time() -> void:
	for bottles: int in [0, 1, 2, 3, 5]:
		equal(_drinker(bottles).conditions().level(&"drunk"), mini(bottles, 3), "%d bottles" % bottles)
	near(_lasts(_drinker(1), &"drunk"), 45.0, 1.0, "one")
	near(_lasts(_drinker(2), &"drunk"), 90.0, 1.0, "two")


func test_a_small_belly_needs_less() -> void:
	equal(_drinker(1, 0.2).conditions().level(&"drunk"), 3, "a monkey")
	equal(_drinker(30, 2000.0).conditions().level(&"drunk"), 1, "a kraken hardly notices")


func test_a_swim_or_lunch_sobers_you_faster() -> void:
	var usual: float = _lasts(_drinker(1), &"drunk")
	var swimmer: Matter = _drinker(1)
	swimmer.pour(&"on", &"sea_water", 1.0)
	check(_lasts(swimmer, &"drunk") < usual / 2.0, "a swim")
	var eater: Matter = _drinker(1)
	eater.pour(&"inside", &"coconut_milk", 0.25)
	check(_lasts(eater, &"drunk") < usual / 2.0, "lunch")


func test_a_wash_takes_the_rum_off() -> void:
	var pirate: Matter = _drinker(0)
	pirate.pour(&"on", &"rum", 0.8)
	for i: int in 4:
		pirate.pour(&"on", &"sea_water", 2.0)
	near(pirate.liters[&"on"][&"rum"] + pirate.liters[&"on"][&"sea_water"], 1.0, 0.0001, "no more than the clothes hold")
	check(pirate.liters[&"on"][&"rum"] < 0.05, "hardly any left")
	near(_lasts(pirate, &"wet"), 30.0, 1.5, "then it dries")


func test_what_has_no_heart_feels_nothing() -> void:
	var barrel: Matter = _drinker(0)
	barrel.pour(&"heart", &"cheer", 1.0)
	equal(barrel.conditions().current(), [] as Array[StringName], "a barrel")


## Everything at once, all of it close enough to set the others off. A chain that feeds itself fails here.
## It takes longer with every new substance and kind of thing, so the seeds are split over processes.
func test_anything_at_all_settles_a() -> void:
	_settles(range(0, 5))


func test_anything_at_all_settles_b() -> void:
	_settles(range(5, 10))


func test_anything_at_all_settles_c() -> void:
	_settles(range(10, 15))


func test_anything_at_all_settles_d() -> void:
	_settles(range(15, 20))


func _settles(seeds: Array) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	for run: int in seeds:
		rng.seed = run
		var things: Things = Things.new()
		for kind: StringName in ThingCatalog.kinds():
			# Enough of each that a crowd could keep itself going, if the rules let it.
			for i: int in 12:
				things.add(StringName("%s/%d" % [kind, i]), kind).at = Vector3(rng.randf(), 0, rng.randf())
		# And everything rubbing against half of everything else.
		for id: StringName in things.all:
			for other: StringName in things.all:
				if id != other and rng.randf() < 0.5:
					things.all[id].touching.append(other)
		for i: int in 60:
			var into: Matter = things.all.values()[rng.randi() % things.all.size()].matter
			var substance: SubstanceKind = SubstanceCatalog.kinds().values()[rng.randi() % SubstanceCatalog.kinds().size()]
			into.pour(substance.lasts.keys()[rng.randi() % substance.lasts.size()], substance.id, rng.randf() * 2.0)
			things.step(rng.randf(), USUAL)
			for place: StringName in into.liters:
				var sum: float = 0.0
				for liters: float in into.liters[place].values():
					check(liters > 0.0, "seed %d: %f liters" % [run, liters])
					sum += liters
				check(sum <= into.kind.room[place] + 0.0001, "seed %d: fits" % run)
		var left: int = 2400
		# Once nothing holds anything, nothing can change anymore.
		while left > 0 and things.all.values().any(func(thing: Things.Thing) -> bool:
				return thing.matter.liters.values().any(func(held: Dictionary) -> bool: return not held.is_empty())):
			things.step(0.25, USUAL)
			left -= 1
		for id: StringName in things.all:
			equal(things.all[id].conditions.current(), [] as Array[StringName], "seed %d: %s settled in 10 minutes" % [run, id])


func test_the_order_of_things_never_matters() -> void:
	var results: Array = []
	for order: Array in [[1, 2, 3], [3, 1, 2]]:
		var things: Things = Things.new()
		for i: int in order:
			things.add(StringName("pirate/%d" % i), &"pirate").at = Vector3(i * 5.0, 0, 0)
		things.all[&"pirate/1"].matter.pour(&"inside", &"rum", 1.0)
		for i: int in 40:
			things.step(0.25, USUAL)
		results.append([1, 2, 3].map(func(i: int) -> Dictionary: return things.all[StringName("pirate/%d" % i)].conditions.levels))
	equal(results[0], results[1], "the same either way")
	check(results[0][1].has(&"merry") and not results[0][2].has(&"merry"), "only those within reach")


func test_stats_combine() -> void:
	near(Conditions.new().stat(&"walk"), 1.0, 0.0001, "nothing the matter")
	near(Conditions.new().stat(&"stagger"), 0.0, 0.0001, "walks straight")
	var pirate: Conditions = Conditions.from_data({"wet": 1, "drunk": 2, "from_a_newer_game": 1})
	var wet: ConditionKind = ConditionCatalog.kind(&"wet")
	var drunk: ConditionKind = ConditionCatalog.kind(&"drunk")
	near(pirate.stat(&"walk"), wet.stats[&"walk"] * pow(drunk.stats[&"walk"], 2), 0.0001, "shares multiply")
	near(pirate.stat(&"stagger"), drunk.stats[&"stagger"] * 2.0, 0.0001, "amounts add up")
	equal(Conditions.from_data(JSON.parse_string(JSON.stringify(pirate.to_data()))).levels, pirate.levels, "survives a message")
