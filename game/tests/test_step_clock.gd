extends TestCase
## Stamps for things that move in fixed steps, on a PC whose frames are uneven.

const STEP: float = 1.0 / 60.0

var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func before_each() -> void:
	_random.seed = 5


## Runs steps the way Godot does: a late frame runs several at once. Returns (stamp, real time) for each.
func _play(clock: StepClock, seconds: float, longest_frame: float, rate: float = 1.0) -> Array[Vector2]:
	var stamps: Array[Vector2] = []
	var real: float = 0.0
	var owed: float = 0.0
	while real < seconds:
		var frame: float = _random.randf_range(0.004, longest_frame)
		real += frame
		owed += frame
		while owed >= STEP:
			owed -= STEP
			stamps.append(Vector2(clock.advance(STEP, real * rate), real * rate))
	return stamps


func test_steps_run_in_a_bunch_are_still_stamped_evenly() -> void:
	var stamps: Array[Vector2] = _play(StepClock.new(), 20.0, 0.06)
	for i: int in range(1, stamps.size()):
		var gap: float = stamps[i].x - stamps[i - 1].x
		if absf(gap - STEP) > STEP * 0.051:
			check(false, "step %d took %.1f ms" % [i, gap * 1000.0])
			return


func test_follows_the_real_time() -> void:
	for stamp: Vector2 in _play(StepClock.new(), 20.0, 0.03, 1.01):
		if absf(stamp.x - stamp.y) > 0.04:
			near(stamp.x, stamp.y, 0.04, "stamp")
			return


func test_catches_up_at_once_after_a_freeze() -> void:
	var clock: StepClock = StepClock.new()
	near(clock.advance(STEP, 50.0), 50.0, 0.0001, "starts at the real time")
	near(clock.advance(STEP, 53.0), 53.0, 0.0001, "after three frozen seconds")
