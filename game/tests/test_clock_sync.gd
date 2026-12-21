extends TestCase

const TRUE_OFFSET: float = 123.4

var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func before_each() -> void:
	_random.seed = 7


## One ping: each direction takes 50 ms plus its own random extra.
func _ping(sync: ClockSync, local: float, jitter: float) -> void:
	var there: float = 0.05 + _random.randf() * jitter
	var back: float = 0.05 + _random.randf() * jitter
	sync.add_sample(local, local + there + TRUE_OFFSET, local + there + back)


func test_first_sample_sets_the_clock_at_once() -> void:
	var sync: ClockSync = ClockSync.new()
	check(not sync.is_ready(), "not ready before a sample")
	_ping(sync, 1.0, 0.0)
	check(sync.is_ready(), "ready after one")
	near(sync.offset(), TRUE_OFFSET, 0.001, "offset")


func test_settles_despite_uneven_delays() -> void:
	var sync: ClockSync = ClockSync.new()
	var local: float = 0.0
	for i: int in 10:
		_ping(sync, local, 0.04)
		for step: int in 30:
			sync.advance(1.0 / 60.0)
		local += 0.5
	near(sync.offset(), TRUE_OFFSET, 0.010, "offset")


func test_time_never_runs_backward() -> void:
	var sync: ClockSync = ClockSync.new()
	sync.add_sample(0.0, 100.55, 0.1)
	var local: float = 0.1
	var shown: float = local + sync.offset()
	# The host's clock turns out to be half a second behind the first guess.
	for ping: int in 12:
		sync.add_sample(local, local + 100.04, local + 0.08)
		for step: int in 60:
			local += 1.0 / 60.0
			sync.advance(1.0 / 60.0)
			var next: float = local + sync.offset()
			check(next > shown, "went from %f to %f" % [shown, next])
			shown = next
	near(sync.offset(), 100.0, 0.010, "corrected in the end")


func test_measures_one_way_delay() -> void:
	var sync: ClockSync = ClockSync.new()
	for i: int in 5:
		_ping(sync, float(i), 0.0)
	near(sync.one_way_delay(), 0.05, 0.001, "delay")
