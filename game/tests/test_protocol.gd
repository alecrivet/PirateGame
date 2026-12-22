extends TestCase
## What two PCs must share to play together, as Protocol sees it.

const CALL: String = """extends Node

@rpc("any_peer", "call_local", "reliable")
func _ask(slot: int) -> void:
	pass
"""


func _script(source: String) -> GDScript:
	var script: GDScript = GDScript.new()
	script.source_code = source
	script.reload()
	return script


func _rpcs(source: String) -> String:
	return "\n".join(Protocol.rpc_lines("res://made.gd", _script(source)))


func test_rpc_arguments_and_settings_change_it() -> void:
	var usual: String = _rpcs(CALL)
	check("_ask" in usual, "the call is listed")
	for change: Array in [["slot: int", "slot: float"], ["slot: int", "place: int"], ["slot: int", "slot: int, more: int"],
			["slot: int", "slot: Array[int]"], ["_ask", "_tell"], ["any_peer", "authority"], ["call_local", "call_remote"],
			["\"reliable\"", "\"unreliable\""], ["\"reliable\"", "\"reliable\", 1"]]:
		check(_rpcs(CALL.replace(change[0], change[1])) != usual, "%s to %s" % change)


func test_comments_line_endings_and_code_do_not() -> void:
	var usual: String = _rpcs(CALL)
	equal(_rpcs(CALL.replace("\tpass", "\t# Says something.\n\tprint(slot)")), usual, "comment and body")
	equal(_rpcs(CALL.replace("\r", "").replace("\n", "\r\n")), usual, "Windows line endings")
	equal(_rpcs(CALL + "\n\nfunc _local(a: int) -> void:\n\tpass\n"), usual, "a function nobody calls from afar")


func test_a_new_content_name_changes_it_and_a_number_does_not() -> void:
	var usual: PackedStringArray = Protocol.name_lines("items.json", {"rum": {"weight": 1.0, "name": "Rum"}})
	equal(Protocol.name_lines("items.json", {"rum": {"weight": 2.0, "name": "Grog"}}), usual, "tuned and renamed on screen")
	check(Protocol.name_lines("items.json", {"rum": {"weight": 1.0}, "gin": {"weight": 1.0}}) != usual, "new entry")
	check(Protocol.name_lines("seas.json", {"ice": {"props": {"floe": {}}}}) \
			!= Protocol.name_lines("seas.json", {"ice": {"props": {}}}), "new entry inside an entry")
	equal(Protocol.name_lines("ship.json", {"max_speed": 8.0}).size(), 0, "plain numbers have no names")


func test_what_shapes_the_world_changes_it_and_its_looks_do_not() -> void:
	var kind: Dictionary = {"name": "Ice", "colors": ["#000000"], "spacing": 90.0, "seabed": ["#111111"]}
	var usual: String = Protocol.shape_line("seas.json", kind)
	equal(Protocol.shape_line("seas.json", kind.merged({"name": "Cold", "colors": ["#ffffff"], "seabed": []}, true)),
			usual, "looks")
	check(Protocol.shape_line("seas.json", kind.merged({"spacing": 91.0}, true)) != usual, "spacing")
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	equal(Protocol.world_line(world.merged({"sun_strength": 9.0}, true)), Protocol.world_line(world), "the sun")
	check(Protocol.world_line(world.merged({"seed": 9.0}, true)) != Protocol.world_line(world), "the seed")


## A number the land is made from, but that Protocol leaves out, would put friends on different islands.
func test_every_number_the_land_is_made_from_is_in_it() -> void:
	var reads: RegEx = RegEx.create_from_string("\"world\\.(\\w+)\"")
	for file: String in ["island_map", "island_generator", "island_catalog", "terrain_data", "world"]:
		var code: String = FileAccess.get_file_as_string("res://world/%s.gd" % file)
		for found: RegExMatch in reads.search_all(code):
			check(found.get_string(1) in Protocol.WORLD_NUMBERS, "world.%s, read by %s.gd" % [found.get_string(1), file])


func test_revision_changes_it_and_order_does_not() -> void:
	var lines: PackedStringArray = ["b", "a", "c"]
	equal(Protocol.digest(lines, 1), Protocol.digest(PackedStringArray(["c", "b", "a"]), 1), "order")
	check(Protocol.digest(lines, 1) != Protocol.digest(lines, 2), "revision")
	check(Protocol.work_out(Protocol.REVISION + 1) != Protocol.fingerprint(), "revision, for real")


func test_the_game_has_all_of_it() -> void:
	var started: int = Time.get_ticks_usec()
	var lines: PackedStringArray = Protocol.parts()
	print("          protocol %s in %.1f ms" % [Protocol.fingerprint(), (Time.get_ticks_usec() - started) / 1000.0])
	var all: String = "\n".join(lines)
	for wanted: String in ["rpc res://net/session.gd _receive_roster(entries:", "rpc res://items/item_world.gd",
			"name items.json/rum", "name islands.json/kinds/jungle", "name emotes.json/wave", "name creatures.json/slime",
			"name features.json/guns", "packed ", "shape ships/sloop_layout.json", "generator ", "engine "]:
		check(wanted in all, "has " + wanted)
	check(not "res://tests/" in all, "tests aren't exported, so they can't count")
	Tuning.override("ship.max_speed", 99.0)
	equal(Protocol.work_out(), Protocol.fingerprint(), "a tuned number")
	Tuning.reload()


func test_the_build_has_a_name() -> void:
	equal(Protocol.build(), "dev", "a checkout")
