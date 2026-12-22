extends TestCase
## The sea is always heard, and every PC hears a sail when it starts to move.

const FRAME: float = 1.0 / 60.0

var ship: Ship


func after_each() -> void:
	if ship != null:
		ship.free()
		ship = null


func _flaps(flap: SailFlap, sails: Array[float]) -> int:
	var count: int = 0
	for sail: float in sails:
		count += int(flap.starts(sail, FRAME))
	return count


func _still(sail: float, seconds: float = 1.0) -> Array[float]:
	var sails: Array[float] = []
	sails.resize(roundi(seconds / FRAME))
	sails.fill(sail)
	return sails


func _moving(from: float, to: float) -> Array[float]:
	var sails: Array[float] = []
	while not is_equal_approx(from, to):
		from = move_toward(from, to, ShipControl.SAIL_PER_SECOND * FRAME)
		sails.append(from)
	return sails


func test_a_sail_flaps_once_each_time_it_moves() -> void:
	var flap: SailFlap = SailFlap.new()
	equal(_flaps(flap, _still(0.0)), 0, "furled and still")
	equal(_flaps(flap, _moving(0.0, 0.5)), 1, "raised halfway")
	equal(_flaps(flap, _still(0.5)), 0, "resting")
	equal(_flaps(flap, _moving(0.5, 1.0)), 1, "raised fully")
	equal(_flaps(flap, _still(1.0)), 0, "resting again")
	equal(_flaps(flap, _moving(1.0, 0.0)), 1, "lowered")


func test_a_short_gap_in_updates_is_not_a_second_flap() -> void:
	var flap: SailFlap = SailFlap.new()
	_flaps(flap, _still(0.0))
	equal(_flaps(flap, _moving(0.0, 0.25) + _still(0.25, 0.2) + _moving(0.25, 0.5)), 1, "one movement")


func test_a_sail_already_up_when_first_seen_is_silent() -> void:
	equal(_flaps(SailFlap.new(), _still(1.0)), 0, "nothing moved")


func test_waves_are_quieter_high_up_but_never_silent() -> void:
	near(SeaSound.loudness(0.0), Tuning.number("sound.waves_loudness"), 0.001, "at sea level")
	near(SeaSound.loudness(-3.0), SeaSound.loudness(0.0), 0.001, "under the water")
	check(SeaSound.loudness(20.0) < SeaSound.loudness(5.0), "fades with height")
	near(SeaSound.loudness(500.0), Tuning.number("sound.waves_loudness_high_up"), 0.001, "on a mountain")
	check(SeaSound.loudness(500.0) > 0.0, "still heard")


func test_the_sea_plays_and_repeats() -> void:
	var sea: SeaSound = SeaSound.new()
	add_child(sea)
	check(sea.playing, "playing")
	var stream: AudioStreamWAV = sea.stream as AudioStreamWAV
	equal(stream.loop_mode, AudioStreamWAV.LOOP_FORWARD, "loops")
	equal(stream.loop_begin, 0, "from the start")
	near(float(stream.loop_end) / stream.mix_rate, stream.get_length(), 0.001, "to the end")
	sea.free()


func test_the_sea_follows_the_camera() -> void:
	var camera: Camera3D = Camera3D.new()
	add_child(camera)
	camera.make_current()
	var sea: SeaSound = SeaSound.new()
	add_child(sea)
	for height: float in [2.0, 30.0]:
		camera.position.y = height
		await get_tree().process_frame
		await get_tree().process_frame
		near(sea.volume_linear, SeaSound.loudness(height), 0.001, "loudness at %d m" % int(height))
	sea.free()
	camera.free()


func test_the_sea_is_muffled_under_water() -> void:
	var sea: SeaSound = SeaSound.new()
	add_child(sea)
	var bus: int = AudioServer.get_bus_index(sea.bus)
	check(bus > 0, "it has a bus of its own")
	var filter: AudioEffectLowPassFilter = AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
	near(filter.cutoff_hz, Tuning.number("sound.muffled_above_hz"), 0.001, "takes away the high sounds")
	for under: bool in [true, false]:
		sea.muffle(under)
		equal(AudioServer.is_bus_effect_enabled(bus, 0), under, "muffled")
	sea.free()


func _add_ship() -> void:
	ship = Ship.new()
	ship.setup(1, ShipLayout.load_file("res://ships/sloop_layout.json"))
	add_child(ship)


## Sends the ship through the same packing as a real update from the host.
func _receive(time: float, sail: float) -> void:
	var sent: ShipState = ShipState.new()
	sent.id = 1
	sent.time = time
	sent.sail = sail
	ship.receive(StateCodec.unpack(StateCodec.pack([], [sent])).ships[0])


func test_the_hosts_ship_is_heard() -> void:
	_add_ship()
	ship.state.time = 1.0
	await wait(0.5)
	check(not ship.sail_sound.playing, "silent at rest")
	ship.state.sail = 0.1
	check(await until(func() -> bool: return ship.sail_sound.playing, 0.5), "flaps")


func test_a_ship_seen_by_a_client_is_heard() -> void:
	_add_ship()
	# As when joining: the ship is drawn once before its first update.
	await get_tree().process_frame
	_receive(10.0, 1.0)
	_receive(11.0, 1.0)
	for i: int in 60:
		ship.update_pose(10.0 + i * FRAME)
		await get_tree().process_frame
		check(not ship.sail_sound.playing, "silent when joining a ship under sail")
	_receive(12.0, 0.6)
	var heard: bool = false
	for i: int in 60:
		ship.update_pose(11.0 + i * FRAME)
		await get_tree().process_frame
		heard = heard or ship.sail_sound.playing
	check(heard, "flaps when lowered")


func test_a_far_ship_is_out_of_earshot() -> void:
	_add_ship()
	near(ship.sail_sound.max_distance, Tuning.number("sound.sail_heard_within"), 0.001, "range")
	check(ship.sail_sound.position.y > ship.layout.deck_height, "comes from the sail")
