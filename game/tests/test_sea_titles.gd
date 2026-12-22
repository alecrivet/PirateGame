extends TestCase

const STEP: float = 0.1
const TWO: String = """{
	"thick": {"name": "Thick water", "patch_size": 200.0, "share": 0.4, "clear_of_dock": 100.0, "ship_pace": 1.0, "swim_pace": 1.0,
		"sight": 20.0, "light_depth": 10.0, "drift": ["sea_specks"], "colors": ["#000000", "#111111", "#222222", "#333333", "#444444"], "props": {}, "creatures": {}},
	"cold": {"name": "Cold water", "patch_size": 300.0, "share": 0.4, "clear_of_dock": 100.0, "ship_pace": 1.0, "swim_pace": 1.0,
		"sight": 20.0, "light_depth": 10.0, "drift": ["sea_specks"], "colors": ["#000000", "#111111", "#222222", "#333333", "#444444"], "props": {}, "creatures": {}}
}"""

var _sea: SeaBiomes
var _titles: SeaTitles
var _seconds: float = Tuning.number("hud.sea_title_seconds")


func before_each() -> void:
	_sea = SeaBiomes.new(4, Vector2.ZERO, func(_point: Vector2, _draft: float) -> bool: return false, SeaBiomeCatalog.parse(TWO))
	_titles = SeaTitles.new(_sea)


## A place with this much of each biome, give or take a little.
func _place(thick: float, cold: float) -> Vector2:
	for i: int in 200000:
		var at: Vector2 = Vector2.from_angle(i * 2.4) * (i * 0.02)
		if absf(_sea.amount(&"thick", at) - thick) < 0.03 and absf(_sea.amount(&"cold", at) - cold) < 0.03:
			return at
	check(false, "no place with %s and %s" % [thick, cold])
	return Vector2.ZERO


## What shows after staying somewhere for a while.
func _stay(at: Vector2, seconds: float) -> String:
	var text: String = ""
	for i: int in roundi(seconds / STEP):
		text = _titles.step(at, STEP)
	return text


func test_names_a_biome_for_a_few_seconds() -> void:
	equal(_stay(_place(0.0, 0.0), 1.0), "", "in plain water")
	var inside: Vector2 = _place(1.0, 0.0)
	equal(_titles.step(inside, STEP), "Thick water", "on the way in")
	equal(_stay(inside, _seconds - 0.5), "Thick water", "just before the time is up")
	equal(_stay(inside, 1.0), "", "after that")
	equal(_stay(inside, 60.0), "", "a minute later")


func test_names_it_again_after_leaving() -> void:
	_stay(_place(1.0, 0.0), _seconds + 1.0)
	equal(_titles.step(_place(0.0, 0.0), STEP), "", "outside")
	equal(_titles.step(_place(1.0, 0.0), STEP), "Thick water", "back again")


func test_does_not_flicker_at_the_border() -> void:
	var fuller: Vector2 = _place(Tuning.number("hud.sea_title_enter") + 0.1, 0.0)
	var thinner: Vector2 = _place(Tuning.number("hud.sea_title_enter") - 0.1, 0.0)
	equal(_titles.step(thinner, STEP), "", "not in it yet")
	equal(_titles.step(fuller, STEP), "Thick water", "in it")
	_stay(fuller, _seconds)
	for i: int in 50:
		equal(_titles.step(thinner, STEP) + _titles.step(fuller, STEP), "", "rocking over the border, time %d" % i)


func test_names_both_where_two_meet() -> void:
	equal(_titles.step(_place(1.0, 1.0), STEP), "Thick water\nCold water", "arriving in both")
	_stay(_place(0.0, 0.0), 1.0)
	_stay(_place(1.0, 0.0), _seconds + 1.0)
	equal(_titles.step(_place(1.0, 1.0), STEP), "Cold water", "only the new one")
