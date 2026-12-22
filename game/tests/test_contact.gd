extends TestCase
## Things that touch share what's on them, and the sections of a deck that can be touched.

const DRY: Dictionary[StringName, float] = {&"on": 0.0, &"inside": 0.0, &"body": 0.0, &"heart": 0.0, &"contact": 1.0}
const USUAL: Dictionary[StringName, float] = {&"on": 1.0, &"inside": 1.0, &"body": 1.0, &"heart": 1.0, &"contact": 1.0}


func _on(things: Things, id: StringName, substance: StringName = &"rum") -> float:
	return things.all[id].matter.liters[&"on"].get(substance, 0.0)


func _total(things: Things, substance: StringName) -> float:
	var sum: float = 0.0
	for id: StringName in things.all:
		sum += _on(things, id, substance)
	return sum


func _soaked_deck() -> Things:
	var things: Things = Things.new()
	things.add(&"deck/a", &"deck")
	things.add(&"deck/b", &"deck")
	things.add(&"pirate/1", &"pirate")
	things.all[&"deck/a"].matter.pour(&"on", &"rum", 0.33)
	return things


func _steps(things: Things, count: int, speeds: Dictionary[StringName, float] = DRY) -> void:
	for i: int in count:
		things.step(0.25, speeds)


func test_touching_evens_out_how_full_they_are() -> void:
	var things: Things = _soaked_deck()
	things.all[&"pirate/1"].touching = [&"deck/a"]
	things.step(0.25, DRY)
	var first: float = _on(things, &"pirate/1")
	check(first > 0.0 and first < 0.15, "a little each step, got %f" % first)
	_steps(things, 80)
	var deck: float = things.all[&"deck/a"].matter.kind.room[&"on"]
	var pirate: float = things.all[&"pirate/1"].matter.kind.room[&"on"]
	near(_on(things, &"deck/a") / deck, _on(things, &"pirate/1") / pirate, 0.01, "equally full")
	near(_total(things, &"rum"), 0.33, 0.0001, "not a drop more or less")
	near(_on(things, &"deck/b"), 0.0, 0.0001, "nothing touches the other")


func test_footprints_follow_you() -> void:
	var things: Things = _soaked_deck()
	things.all[&"pirate/1"].touching = [&"deck/a"]
	_steps(things, 3)
	things.all[&"pirate/1"].touching = [&"deck/b"]
	_steps(things, 3)
	check(_on(things, &"deck/b") > 0.01, "some left behind")
	check(things.all[&"deck/b"].conditions.level(&"slick") > 0, "and it shows")
	near(_total(things, &"rum"), 0.33, 0.0001, "conserved")


func test_only_what_is_on_a_thing_rubs_off() -> void:
	var things: Things = Things.new()
	for i: int in 2:
		things.add(StringName("pirate/%d" % i), &"pirate")
	things.all[&"pirate/0"].touching = [&"pirate/1"]
	things.all[&"pirate/0"].matter.pour(&"inside", &"rum", 1.0)
	things.all[&"pirate/0"].matter.pour(&"heart", &"cheer", 1.0)
	_steps(things, 8)
	equal(things.all[&"pirate/1"].matter.is_empty(), true, "insides stay inside")


## Many at once, touching many: nothing is made, lost or overfilled, in any order.
func test_contact_never_multiplies() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	for run: int in 20:
		var results: Array[Dictionary] = []
		for flipped: bool in [false, true]:
			rng.seed = run
			var ids: Array = range(8)
			if flipped:
				ids.reverse()
			var things: Things = Things.new()
			for i: int in ids:
				things.add(StringName("thing/%d" % i), &"pirate" if i % 2 == 0 else &"deck")
			for i: int in 8:
				var thing: Things.Thing = things.all[StringName("thing/%d" % i)]
				thing.matter.pour(&"on", &"rum" if rng.randf() < 0.5 else &"sea_water", rng.randf())
				for j: int in 8:
					if i != j and rng.randf() < 0.4:
						thing.touching.append(StringName("thing/%d" % j))
			var before: float = _total(things, &"rum") + _total(things, &"sea_water")
			_steps(things, 40)
			near(_total(things, &"rum") + _total(things, &"sea_water"), before, 0.01, "seed %d: conserved" % run)
			var found: Dictionary = {}
			for id: StringName in things.all:
				var sum: float = 0.0
				for liters: float in things.all[id].matter.liters[&"on"].values():
					check(liters > 0.0, "seed %d: no negative liters" % run)
					sum += liters
				check(sum <= things.all[id].matter.kind.room[&"on"] + 0.0001, "seed %d: fits" % run)
				found[id] = snappedf(sum, 0.0001)
			results.append(found)
		for id: StringName in results[0]:
			near(results[1][id], results[0][id], 0.001, "seed %d: order never matters" % run)


func test_a_spill_dries() -> void:
	var things: Things = _soaked_deck()
	_steps(things, 500, USUAL)
	equal(things.all[&"deck/a"].conditions.current(), [] as Array[StringName], "dry again")


func test_the_sea_washes_it_off() -> void:
	var things: Things = _soaked_deck()
	things.all[&"deck/a"].matter.pour(&"on", &"sea_water", 20.0)
	check(_on(things, &"deck/a") < 0.02, "hardly any rum left")


func test_any_ship_has_sections_by_the_same_rule() -> void:
	var sloop: ShipLayout = ShipLayout.load_file("res://ships/sloop_layout.json")
	var sections: Array[Rect2] = DeckSections.of(sloop, 2.5)
	check(sections.size() >= 6, "a sloop has several, got %d" % sections.size())
	equal(DeckSections.of(sloop, 2.5), sections, "the same every time")
	var bow: int = DeckSections.under(sections, Vector3(0, sloop.deck_height, -5))
	var stern: int = DeckSections.under(sections, Vector3(0, sloop.deck_height, 5))
	check(bow >= 0 and stern >= 0 and bow != stern, "one end apart from the other")
	equal(DeckSections.under(sections, Vector3(30, sloop.deck_height, 0)), -1, "off the ship")
	equal(DeckSections.id(3, 4), &"ship/3/deck/4", "permanent ids")
	var barge: ShipLayout = ShipLayout.new()
	barge.deck_height = 2.0
	barge.boxes = [AABB(Vector3(-5, 0, -20), Vector3(10, 2, 40))]
	equal(DeckSections.of(barge, 2.5).size(), 64, "a big new ship needs no code")


func test_breakables_are_checked() -> void:
	var good: Dictionary = {"name": "Jug", "category": "drink", "weight": 1, "stack": 1, "model": "item_rum", "about": "x",
			"holds": {"rum": 0.5}, "breaks": "smash"}
	equal(ItemCatalog.check_text(JSON.stringify({"jug": good})), "", "a good one")
	good["breaks"] = "drips"
	equal(ItemCatalog.check_text(JSON.stringify({"jug": good})), "items.json: \"jug\": \"breaks\" must name a burst in effects.json", "not a burst")
	good["breaks"] = "smash"
	good["holds"] = {"cheer": 1.0}
	check(ItemCatalog.check_text(JSON.stringify({"jug": good})).contains("\"holds\""), "what can't be on anything can't spill")
	equal(ItemCatalog.check_text(FileAccess.get_file_as_string(ItemCatalog.PATH)), "", "items.json")
