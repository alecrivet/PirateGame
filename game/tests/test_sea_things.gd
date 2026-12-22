extends GameTestCase
## Icebergs taking part, between whole games. The sea here is all ice, and there's no land.

const REAL_TIME := true
const ICE: String = """{"ice": {"name": "Ice", "patch_size": 500.0, "share": 1.0, "clear_of_dock": 0.0,
	"ship_pace": 1.0, "swim_pace": 1.0, "sight": 20.0, "light_depth": 10.0, "drift": ["sea_specks"], "colors": ["#000000", "#111111", "#222222", "#333333", "#444444"],
	"props": {"iceberg_floe": {"name": "Iceberg", "spacing": 48.0, "chance": 1.0, "depth": 4.0, "room": 12.0}}, "creatures": {}}}"""

var _sea: SeaBiomes


func _init() -> void:
	port = 32450


func after_each() -> void:
	await super.after_each()
	Tuning.reload()


func _game(aboard: bool) -> Game:
	var game: Game = Game.new()
	game.start_aboard = aboard
	_sea = SeaBiomes.new(7, Vector2(9000, 9000), func(_p: Vector2, _d: float) -> bool: return false,
			SeaBiomeCatalog.parse(ICE))
	game.ground.sea = _sea
	(game.conditions.get_node("SeaThings") as SeaThings).props = SeaProps.new(_sea)
	add_game_branch(game)
	return game


func _bergs(game: Game) -> Array[StringName]:
	var found: Array[StringName] = []
	for id: StringName in game.conditions.things():
		if String(id).begins_with("ice/") and game.conditions.on_thing(id).level(&"humming") > 0:
			found.append(id)
	found.sort()
	return found


func _voices(game: Game) -> Array[ConditionVoice]:
	var found: Array[ConditionVoice] = []
	for voice: Node in game.get_node("PropEffects").find_children("*", "ConditionVoice", true, false):
		if not voice.is_queued_for_deletion():
			found.append(voice as ConditionVoice)
	return found


func test_icebergs_hum_for_everyone_and_late_joiners() -> void:
	var games: Array[Game] = await _start(1)
	var client: Game = games[1]
	host.conditions.pour(ConditionWorld.player(1), &"inside", {&"rum": 1.0})
	check(await until(func() -> bool: return _bergs(client).size() > 1, 4.0), "bergs hum")
	var late: Game = _join(false, "Late")
	check(await until(func() -> bool: return late.player != null and _bergs(late).size() > 1, 5.0), "and for latecomers")
	await wait(0.5)
	for game: Game in [host, client, late]:
		var voices: Array[ConditionVoice] = _voices(game)
		check(voices.size() > 1, "heard")
		var pitches: Dictionary = {}
		for voice: ConditionVoice in voices:
			check(voice.playing, "playing")
			check(voice.max_distance > 700.0, "from further than the ice is seen")
			pitches[voice.pitch_scale] = true
		check(pitches.size() > 1, "not all on one note")
	equal(_bergs(late), _bergs(host), "the same ones")
	# No picture is taken here, so check what would be drawn.
	var looks: float = SeaThings.kinds()[&"iceberg_floe"]["looks"]
	for holder: Node in client.get_node("PropEffects").get_children():
		if holder.is_queued_for_deletion():
			continue
		var notes: CPUParticles3D = holder.get_node("Humming")
		check((holder as Node3D).position.y > 0.0, "above the water, on top of the ice")
		near(notes.scale.x, looks, 0.001, "as big as the ice's data says")
		check(notes.emitting and notes.amount > 0, "cubes come out")
		near(notes.visibility_range_end, EffectCatalog.VISIBLE_TO * looks, 0.01, "and are seen from far off")


func test_only_icebergs_near_someone_take_part_and_quiet_ones_leave() -> void:
	await _start(0)
	var sea_things: SeaThings = host.conditions.get_node("SeaThings")
	check(await until(func() -> bool: return sea_things.awake().size() > 0, 3.0), "some")
	var here: Vector3 = host.player.motor.world_position()
	var reach: float = Tuning.number("matter.sea_wake_distance")
	var before: Array[StringName] = sea_things.awake()
	for id: StringName in before:
		var spot: SeaSpot = SeaThings.spot(_sea, id)
		check(spot != null and spot.key() == id, "%s is named by where the seed put it" % id)
		check(spot.position.distance_to(Vector2(here.x, here.z)) < reach + 20.0, "%s is near" % id)
	host.player.frozen = true
	host.player.board(host.ships[Game.SLOOP], host.ships[Game.SLOOP].layout.points[&"spawn"])
	host.ships[Game.SLOOP].state.position += Vector2(2000, 0)
	await wait(1.6)
	for id: StringName in before:
		check(not id in sea_things.awake(), "%s was left behind" % id)
	check(sea_things.awake().size() > 0, "and there are new ones here")
