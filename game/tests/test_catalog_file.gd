extends TestCase
## Reading a catalog. A mistake in one has to stop the game, not be skipped.

const Child: GDScript = preload("res://tests/stops_on_typo.gd")


func test_a_typo_stops_the_game_at_launch() -> void:
	for change: Array in [
		['{"cap": {"sise": 1}}', 1, "Hats: typo_catalog.json: \"cap\" has no \"size\""],
		['{"cap": {"size": 1}', 1, "Hats: typo_catalog.json is not valid JSON (line 1: "],
		['[]', 1, "Hats: typo_catalog.json must hold a list of named hats"],
		['{"cap": {"size": 1}}', 0, "Godot"],
	]:
		var file: FileAccess = FileAccess.open(Child.PATH, FileAccess.WRITE)
		file.store_string(change[0])
		file.close()
		var output: Array = []
		var code: int = OS.execute(OS.get_executable_path(), ["--headless", "--path",
				ProjectSettings.globalize_path("res://"), "-s", Child.resource_path], output, true)
		equal(code, change[1], "exit code with %s" % change[0])
		check("".join(output).contains(change[2]), "expected '%s', got '%s'" % [change[2], "".join(output)])
	DirAccess.remove_absolute(Child.PATH)
