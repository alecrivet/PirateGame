extends TestCase


func test_height_stays_in_range() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 1
	var highest: float = 0.0
	for i: int in 10000:
		var at: Vector2 = Vector2(random.randf_range(-4000, 4000), random.randf_range(-4000, 4000))
		highest = maxf(highest, absf(WaveField.height(at, random.randf_range(0, 10000))))
	check(highest <= 0.6, "highest was %f" % highest)
	check(highest > 0.4, "there are real waves: %f" % highest)


func test_same_place_and_time_gives_same_height() -> void:
	equal(WaveField.height(Vector2(12, 34), 56.0), WaveField.height(Vector2(12, 34), 56.0), "height")


func _check_smooth(start: float) -> void:
	for i: int in 500:
		var at: Vector2 = Vector2(i * 1.7, i * -0.9)
		var time: float = start + i * 0.31
		var here: float = WaveField.height(at, time)
		check(absf(WaveField.height(at + Vector2(0.1, 0), time) - here) < 0.05, "smooth across space")
		check(absf(WaveField.height(at, time + 0.05) - here) < 0.05, "smooth over time")


func test_smooth_at_the_start() -> void:
	_check_smooth(0.0)


func test_smooth_after_a_day_of_play() -> void:
	_check_smooth(100000.0)


## The shader repeats this sum, so its inputs must describe the same waves.
func test_shader_inputs_match_the_height() -> void:
	for time: float in [0.0, 3.3, 100000.0]:
		var at: Vector2 = Vector2(31, -17)
		var total: float = 0.0
		for wave: Vector4 in WaveField.shader_waves(time):
			total += wave.z * sin(at.x * wave.x + at.y * wave.y + wave.w)
			check(absf(wave.w) <= TAU, "phase stays small, so shader precision holds")
		near(total, WaveField.height(at, time), 0.0001, "height at %f" % time)
