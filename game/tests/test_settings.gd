extends TestCase
## What players choose is remembered, and mistakes in the list of settings stop the game.

const FILE: String = "user://test_settings.json"


func before_each() -> void:
	_forget()
	Settings.use_file(FILE)


func after_each() -> void:
	_forget()
	Settings.use_file("")


func _forget() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))


func _write(text: String) -> void:
	var file: FileAccess = FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	Settings.use_file(FILE)


func _entry(changes: Dictionary = {}) -> String:
	var entry: Dictionary = {"name": "X", "about": "Y.", "least": 0, "most": 1, "step": 0.1, "start": 0.5}
	entry.merge(changes, true)
	return JSON.stringify({"x": entry})


func test_the_real_list_has_no_mistakes() -> void:
	equal(Settings.check_text(FileAccess.get_file_as_string(Settings.PATH)), "", "settings.json")


func test_mistakes_are_named() -> void:
	equal(Settings.check_text(_entry()), "", "a good entry")
	check("not valid JSON" in Settings.check_text("{"), "broken file")
	check("unknown" in Settings.check_text(_entry({"stpe": 1})), "a typo")
	check("must be text" in Settings.check_text(_entry({"name": 5})), "a name that isn't text")
	check("must be a number" in Settings.check_text(_entry({"most": "1"})), "a limit that isn't a number")
	check("between" in Settings.check_text(_entry({"start": 2})), "starts outside its limits")
	check("step" in Settings.check_text(_entry({"step": 0})), "a step of nothing")
	check("has no \"about\"" in Settings.check_text("{\"x\": {\"name\": \"X\"}}"), "a missing value")


func test_everything_starts_where_the_list_says() -> void:
	for id: StringName in Settings.kinds():
		near(Settings.number(id), Settings.kinds()[id]["start"], 0.0001, id)


func test_choices_survive_a_restart() -> void:
	Settings.choose(&"volume", 0.25)
	Settings.remember(&"name", "Anne")
	Settings.use_file(FILE)
	near(Settings.number(&"volume"), 0.25, 0.0001, "volume")
	equal(Settings.recall(&"name"), "Anne", "name")
	equal(Settings.recall(&"address", "none"), "none", "never typed")


func test_choices_stay_within_limits() -> void:
	Settings.choose(&"volume", 9.0)
	near(Settings.number(&"volume"), 1.0, 0.0001, "chosen")
	_write("{\"chosen\": {\"volume\": -4}, \"typed\": {}}")
	near(Settings.number(&"volume"), 0.0, 0.0001, "from a file")


## A player's own file can be cut short by a crash. That must never keep them out of the game.
func test_a_damaged_file_starts_over() -> void:
	for text: String in ["", "{\"chosen\"", "[]", "{\"chosen\": 5, \"typed\": [1]}",
			"{\"chosen\": {\"volume\": \"loud\", \"gone\": 1}, \"typed\": {\"name\": 7}}"]:
		_write(text)
		near(Settings.number(&"volume"), Settings.kinds()[&"volume"]["start"], 0.0001, "volume after %s" % text)
		equal(Settings.recall(&"name", "Pirate"), "Pirate", "name after %s" % text)
		Settings.choose(&"volume", 0.5)
		Settings.use_file(FILE)
		near(Settings.number(&"volume"), 0.5, 0.0001, "works again after %s" % text)


func test_without_a_file_nothing_is_saved() -> void:
	Settings.use_file("")
	Settings.choose(&"volume", 0.1)
	near(Settings.number(&"volume"), 0.1, 0.0001, "used until closing")
	Settings.use_file(FILE)
	near(Settings.number(&"volume"), Settings.kinds()[&"volume"]["start"], 0.0001, "not kept")


func test_the_camera_obeys() -> void:
	var camera: CameraRig = CameraRig.new()
	camera.turn(Vector2(100, 0))
	var usual: float = camera.yaw
	camera.yaw = 0.0
	Settings.choose(&"mouse_speed", 2.0)
	camera.turn(Vector2(100, 0))
	near(camera.yaw, usual * 2.0, 0.0001, "twice the mouse speed turns twice as far")
	camera.free()
