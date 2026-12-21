extends TestCase

const SEEDS: int = 4
const DOCK: Vector2 = Vector2(30.0, -20.0)
const RED: String = """"red": {"name": "Red", "patch_size": 200.0, "share": 0.4, "clear_of_dock": 100.0, "ship_pace": 1.0, "swim_pace": 1.0,
	"colors": ["#500000", "#600000", "#700000", "#800000", "#900000"], "props": {}, "creatures": {}}"""
const WHITE: String = """"white": {"name": "White", "patch_size": 300.0, "share": 0.4, "clear_of_dock": 100.0, "ship_pace": 1.0, "swim_pace": 1.0,
	"colors": ["#b0b0b0", "#c0c0c0", "#d0d0d0", "#e0e0e0", "#f0f0f0"], "props": {}, "creatures": {}}"""


func _sea(world_seed: int, entries: Array = [RED, WHITE]) -> SeaBiomes:
	return SeaBiomes.new(world_seed, DOCK, func(_point: Vector2, _draft: float) -> bool: return false,
			SeaBiomeCatalog.parse("{%s}" % ", ".join(entries)))


## Places all over a 2 km square.
func _places() -> Array[Vector2]:
	var found: Array[Vector2] = []
	for x: int in range(-1000, 1000, 40):
		for z: int in range(-1000, 1000, 40):
			found.append(Vector2(x, z))
	return found


## The biggest difference between two colors, over red, green and blue.
func _apart(a: Color, b: Color) -> float:
	return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))


func test_a_sea_without_biomes_is_plain() -> void:
	equal(SeaColors.new(SeaBiomes.plain()).at(Vector2(700.0, 300.0)), SeaColors.PLAIN, "colors")
	equal(SeaColors.new(_sea(1)).at(DOCK), SeaColors.PLAIN, "colors at the dock")


func test_a_biome_shows_as_much_as_there_is_of_it() -> void:
	for world_seed: int in SEEDS:
		var sea: SeaBiomes = _sea(world_seed, [RED])
		var colors: SeaColors = SeaColors.new(sea)
		var biome: SeaBiome = sea.biomes()[0]
		for at: Vector2 in _places():
			var mixed: Array[Color] = colors.at(at)
			for i: int in SeaBiomeCatalog.COLORS:
				var expected: Color = SeaColors.PLAIN[i].lerp(biome.colors[i], sea.amount(&"red", at))
				if _apart(mixed[i], expected) > 0.001:
					check(false, "seed %d, color %d at %s: expected %s, got %s" % [world_seed, i, at, expected, mixed[i]])


func test_biomes_that_overlap_mix_evenly() -> void:
	for world_seed: int in SEEDS:
		var sea: SeaBiomes = _sea(world_seed)
		var colors: SeaColors = SeaColors.new(sea)
		var both: Array[Vector2] = _places().filter(func(at: Vector2) -> bool:
			return sea.amount(&"red", at) == 1.0 and sea.amount(&"white", at) == 1.0)
		check(not both.is_empty(), "seed %d has no place with both" % world_seed)
		for at: Vector2 in both:
			for i: int in SeaBiomeCatalog.COLORS:
				var half: Color = sea.biomes()[0].colors[i].lerp(sea.biomes()[1].colors[i], 0.5)
				check(_apart(colors.at(at)[i], half) < 0.001, "seed %d, color %d at %s: %s" % [world_seed, i, at, colors.at(at)[i]])


func test_the_order_of_the_file_does_not_matter() -> void:
	var one: SeaColors = SeaColors.new(_sea(2, [RED, WHITE]))
	var other: SeaColors = SeaColors.new(_sea(2, [WHITE, RED]))
	for at: Vector2 in _places():
		for i: int in SeaBiomeCatalog.COLORS:
			check(_apart(one.at(at)[i], other.at(at)[i]) < 0.001, "color %d at %s" % [i, at])


func test_colors_change_gradually() -> void:
	for world_seed: int in SEEDS:
		var colors: SeaColors = SeaColors.new(_sea(world_seed))
		for line: int in 10:
			var last: Array[Color] = colors.at(Vector2(-800.0, line * 90.0))
			for step: int in range(1, 3200):
				var at: Vector2 = Vector2(-800.0 + step * 0.5, line * 90.0)
				var here: Array[Color] = colors.at(at)
				if _apart(here[2], last[2]) > 0.12:
					check(false, "seed %d jumps from %s to %s at %s" % [world_seed, last[2], here[2], at])
				last = here
