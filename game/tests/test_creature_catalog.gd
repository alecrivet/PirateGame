extends TestCase

const ONE: String = """{
	"hopper": {"model": "barrel", "size": 2.0, "draft": 0.8, "notice": 18.0, "wind_up": 1.0,
		"leap_height": 3.8, "leap_length": 16.0, "leap_time": 1.5, "rest": 5.0, "shove": 10.0, "leaves": {"goo": 0.5}, "splash": "splash"}
}"""


func test_the_real_files_are_right() -> void:
	equal(CreatureCatalog.check_text(FileAccess.get_file_as_string(CreatureCatalog.PATH)), "", "creatures.json")
	var living: int = 0
	for biome: SeaBiome in SeaBiomeCatalog.biomes().values():
		equal(CreatureCatalog.check_homes(biome, CreatureCatalog.kinds()), "", "creatures of %s" % biome.id)
		living += biome.creatures.size()
	check(living > 0, "something lives in the sea")


func test_reads_everything() -> void:
	var hopper: CreatureKind = CreatureCatalog.parse(ONE)[&"hopper"]
	equal([hopper.id, hopper.model], [&"hopper", &"barrel"], "names")
	equal([hopper.size, hopper.draft, hopper.notice, hopper.wind_up, hopper.leap_height, hopper.leap_length,
			hopper.leap_time, hopper.rest, hopper.shove], [2.0, 0.8, 18.0, 1.0, 3.8, 16.0, 1.5, 5.0, 10.0], "numbers")
	equal([hopper.leaves[&"goo"], hopper.splash], [0.5, &"splash"], "what it leaves behind")


func test_mistakes_in_the_file_are_named() -> void:
	equal(CreatureCatalog.check_text(ONE), "", "the example is right")
	for change: Array in [
		["\"size\": 2.0, ", "", "hopper\" has no \"size\""],
		["\"model\": \"barrel\", ", "", "hopper\" has no \"model\""],
		["\"size\": 2.0", "\"size\": \"big\"", "\"size\" must be a number"],
		["\"leap_time\": 1.5", "\"leap_time\": 0.0", "\"leap_time\" must be a number from"],
		["\"size\"", "\"sise\": 1.0, \"size\"", "unknown setting called \"sise\""],
		["\"barrel\"", "\"barrle\"", "no model called \"barrle\""],
		["\"barrel\"", "7", "\"model\" must be text"],
		["{\"goo\"", "{\"gloop\"", "no substance called \"gloop\""],
		["\"splash\": \"splash\"", "\"splash\": \"splosh\"", "no effect called \"splosh\""],
		["{", "", "not valid JSON"],
	]:
		var at: int = ONE.find(change[0])
		check(at >= 0, "the example has %s" % change[0])
		var issue: String = CreatureCatalog.check_text(ONE.substr(0, at) + change[1] + ONE.substr(at + (change[0] as String).length()))
		check(issue.contains(change[2]), "expected a message with '%s', got '%s'" % [change[2], issue])


func test_a_creature_nobody_described_is_named() -> void:
	var biome: SeaBiome = SeaBiome.new()
	biome.id = &"somewhere"
	biome.creatures = [SeaRule.new()]
	biome.creatures[0].kind = &"kraken"
	var issue: String = CreatureCatalog.check_homes(biome, CreatureCatalog.parse(ONE))
	check(issue.contains("somewhere") and issue.contains("kraken"), "got '%s'" % issue)
	biome.creatures[0].kind = &"hopper"
	equal(CreatureCatalog.check_homes(biome, CreatureCatalog.parse(ONE)), "", "described")
