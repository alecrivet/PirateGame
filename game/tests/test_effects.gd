extends TestCase
## Every effect keeps to the limits in docs/design/vfx-bible.md.

const GOOD := {"about": "Wet.", "kind": "loop", "count": 5, "seconds": 1, "size": 0.125, "colors": ["#ffffff"],
		"area": [1, 1, 1], "height": 0, "speed": 1, "rise": 0, "glows": false}


func test_shipped_effects_are_valid() -> void:
	var text: String = FileAccess.get_file_as_string(EffectCatalog.PATH)
	equal(EffectCatalog.check_text(text), "", "effects.json")
	for id: String in JSON.parse_string(text):
		var made: CPUParticles3D = EffectCatalog.create(StringName(id))
		check(made.mesh is BoxMesh, id + " is made of cubes")
		check(made.visibility_range_end > 0.0, id + " isn't drawn far away")
		check(made.visibility_range_begin > 1.0, id + " never fills the screen")
		made.free()
	check(EffectCatalog.has(PlayerEffects.SPLASH), "splash")


func test_mistakes_name_the_effect() -> void:
	var wrong: Dictionary[String, Array] = {
		" must have 1 to 64 cubes": ["count", 500],
		": cubes must last up to 2 seconds": ["seconds", 5],
		": \"size\" must be 0.0625, 0.125 or 0.25": ["size", 0.1],
		" must have 1 to 4 colors": ["colors", []],
		": bleu isn't a color such as \"#ECB840\"": ["colors", ["bleu"]],
		": \"kind\" must be one of loop, burst": ["kind", "forever"],
		": \"area\" must be three numbers": ["area", [1, 2]],
		": \"about\" must say what it tells the player": ["about", ""],
		" has an unknown setting called \"texture\"": ["texture", "smoke.png"],
	}
	equal(EffectCatalog.check_text(JSON.stringify({"it": GOOD})), "", "a good one")
	for message: String in wrong:
		var bad: Dictionary = GOOD.duplicate()
		bad[wrong[message][0]] = wrong[message][1]
		equal(EffectCatalog.check_text(JSON.stringify({"it": bad})), "effects.json: \"it\"" + message, "message")
