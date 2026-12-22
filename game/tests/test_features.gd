extends NetTestCase
## Switching features on and off, alone and between PCs.

const REAL_TIME := true
const GOOD := {"name": "Fishing", "on": false}


func _init() -> void:
	port = 30100


func test_shipped_features_are_valid() -> void:
	equal(Features.check_text(FileAccess.get_file_as_string(Features.PATH)), "", "features.json")


func test_mistakes_name_the_feature() -> void:
	var wrong: Dictionary[String, Array] = {
		": \"on\" must be true or false": ["on", "yes"],
		" must have a name": ["name", ""],
		" may only have a name and on": ["onn", true],
	}
	equal(Features.check_text(JSON.stringify({"fishing": GOOD})), "", "a good one")
	for message: String in wrong:
		var bad: Dictionary = GOOD.duplicate()
		bad[wrong[message][0]] = wrong[message][1]
		equal(Features.check_text(JSON.stringify({"fishing": bad})), "features.json: \"fishing\"" + message, "message")


func test_choices_switch_them() -> void:
	equal(Features.new("-conditions").on(&"conditions"), false, "off")
	equal(Features.new("conditions").on(&"conditions"), true, "on")


func test_debugging_is_usual_for_whoever_asked_for_it() -> void:
	equal(Features.new(Features.usual_choices("-guns", true)).on(&"debug_table"), true, "asked for")
	equal(Features.new(Features.usual_choices("-guns", true)).on(&"guns"), false, "with the other choices")
	equal(Features.new(Features.usual_choices("", false)).on(&"debug_table"), false, "not asked for")


func test_only_the_same_features_are_adopted() -> void:
	var own: Features = Features.new("conditions")
	for data: Variant in [null, {}, {"conditoins": false}, {"conditions": 1}, {"conditions": false, "more": true}]:
		check(not own.adopt(data), "refused: %s" % str(data))
	equal(own.on(&"conditions"), true, "unchanged")


func test_everyone_uses_the_hosts() -> void:
	var host: Game = _game()
	host.net.features.override(&"conditions", false)
	host.net.host(Transport.direct_host(port), "Host")
	var guest: Game = _game()
	guest.net.features.override(&"conditions", true)
	guest.net.join(Transport.direct_client("127.0.0.1", port), "Guest")
	check(await until(func() -> bool: return guest.player != null and guest.items.pack() != null, 5.0), "joined")
	equal(guest.net.features.on(&"conditions"), false, "the host switched it off")
	await wait(0.3)
	var rum: int = guest.items.pack().slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.kind == &"rum")
	guest.items.use(rum)
	guest.items._use.rpc_id(1, rum, &"rum")
	await wait(0.3)
	equal(guest.items.pack().total(&"rum"), 1, "can't be drunk, even by asking the host directly")
	guest.net.leave()
	equal(guest.net.features.on(&"conditions"), Features.new().on(&"conditions"), "their own again")


func _game() -> Game:
	var game: Game = Game.new()
	game.start_aboard = true
	add_game_branch(game)
	return game
