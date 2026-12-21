extends TestCase
## The list of island kinds, and the mistakes it must refuse.


func _good() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(IslandCatalog.PATH))


func _refused(data: Dictionary, about: String, title: String) -> void:
	var issue: String = IslandCatalog.check_text(JSON.stringify(data))
	check(issue.contains(about), "%s: got \"%s\"" % [title, issue])


func test_the_games_own_list_is_fine() -> void:
	equal(IslandCatalog.check_text(FileAccess.get_file_as_string(IslandCatalog.PATH)), "", "no mistakes")
	equal(IslandCatalog.GROUNDS.size(), IslandGenerator.Surface.size(), "a name for every surface")
	for kind: IslandKind in IslandCatalog.main().kinds.values():
		equal(kind.tops.size(), IslandGenerator.Surface.size(), "%s colors" % kind.id)


func test_mistakes_are_refused() -> void:
	check(IslandCatalog.check_text("{").contains("not valid JSON"), "broken JSON")
	var data: Dictionary = _good()
	data["kinds"]["home"].erase("peak")
	_refused(data, "\"home\" has no \"peak\"", "missing number")
	data = _good()
	data["kinds"]["home"]["peek"] = 1.0
	_refused(data, "unknown setting called \"peek\"", "typo")
	data = _good()
	data["kinds"]["home"]["bays"] = 2.0
	_refused(data, "\"bays\" must be a number from", "out of range")
	data = _good()
	data["kinds"]["home"]["smallest"] = 200.0
	data["kinds"]["home"]["largest"] = 100.0
	_refused(data, "\"smallest\" can't be more than \"largest\"", "sizes swapped")
	data = _good()
	data["kinds"]["home"]["colors"]["low"] = ["#123456", "green-ish"]
	_refused(data, "\"low\" must be two colors", "bad color")
	data = _good()
	data["kinds"]["home"]["props"][0]["model"] = "pine_9"
	_refused(data, "no model called \"pine_9\"", "unknown model")
	data = _good()
	data["kinds"]["home"]["props"][0]["chance"] = 0.99
	_refused(data, "add up to more than 1", "too many props")
	data = _good()
	data["first"] = "atlantis"
	_refused(data, "\"first\" must be one of the kinds", "unknown first kind")
	data = _good()
	data["sizes"][0]["share"] = 0.9
	_refused(data, "must add up to 1", "sizes")


func test_every_direction_needs_a_kind() -> void:
	var data: Dictionary = _good()
	for id: String in data["kinds"]:
		if data["kinds"][id]["spread"] == 180.0 and id != data["first"]:
			data["kinds"][id]["to"] = 1000.0
	data["kinds"]["empire"]["spread"] = 20.0
	_refused(data, "nothing grows 1500 m", "a gap in the east")


## Adding a kind takes an entry and nothing else.
func test_a_new_kind_needs_only_an_entry() -> void:
	var data: Dictionary = _good()
	var made: Dictionary = (data["kinds"]["ring"] as Dictionary).duplicate(true)
	made["names"] = {"first": ["Test"], "last": ["Island"]}
	made["promised"] = 130.0
	data["kinds"]["made_up"] = made
	var text: String = JSON.stringify(data)
	equal(IslandCatalog.check_text(text), "", "accepted")
	var land: IslandGenerator = IslandGenerator.new(4, IslandCatalog.parse(text))
	var found: Array[Island] = land.map.islands.filter(func(each: Island) -> bool: return each.kind.id == &"made_up")
	check(not found.is_empty(), "it's in the world")
	equal(found[0].title, "Test Island", "with its own name")
	check(land.height(int(found[0].center.x), int(found[0].center.y)) < -5, "and its own shape")
