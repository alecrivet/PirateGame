extends TestCase


func _blend(a: float, b: float, weight: float) -> float:
	return a + (b - a) * weight


func test_blends_between_neighbors() -> void:
	var buffer: SnapshotBuffer = SnapshotBuffer.new()
	buffer.push(1.0, 0.0)
	buffer.push(2.0, 10.0)
	near(buffer.sample(1.5, _blend), 5.0, 0.0001, "halfway")


func test_sorts_late_arrivals() -> void:
	var buffer: SnapshotBuffer = SnapshotBuffer.new()
	buffer.push(1.0, 0.0)
	buffer.push(3.0, 20.0)
	buffer.push(2.0, 14.0)
	near(buffer.sample(1.5, _blend), 7.0, 0.0001, "between first and late one")


func test_ignores_a_repeat_of_the_same_moment() -> void:
	var buffer: SnapshotBuffer = SnapshotBuffer.new()
	buffer.push(1.0, 0.0)
	buffer.push(1.0, 0.0)
	near(buffer.sample(1.0, _blend), 0.0, 0.0001, "no divide by zero")
	near(buffer.sample(1.2, _blend), 0.0, 0.0001, "no divide by zero after")


func test_carries_on_briefly_then_holds() -> void:
	var buffer: SnapshotBuffer = SnapshotBuffer.new()
	buffer.push(1.0, 0.0)
	buffer.push(2.0, 10.0)
	near(buffer.sample(2.1, _blend), 11.0, 0.0001, "keeps moving")
	near(buffer.sample(2.25, _blend), 12.5, 0.0001, "limit")
	near(buffer.sample(9.0, _blend), 12.5, 0.0001, "holds")


func test_before_the_start_gives_the_oldest() -> void:
	var buffer: SnapshotBuffer = SnapshotBuffer.new()
	buffer.push(1.0, 3.0)
	buffer.push(2.0, 10.0)
	near(buffer.sample(0.0, _blend), 3.0, 0.0001, "oldest")


func test_empty_gives_null() -> void:
	check(SnapshotBuffer.new().sample(1.0, _blend) == null, "null")


func test_map_values_and_clear() -> void:
	var buffer: SnapshotBuffer = SnapshotBuffer.new()
	buffer.push(1.0, 1.0)
	buffer.push(2.0, 2.0)
	buffer.map_values(func(value: float) -> float: return value * 10.0)
	near(buffer.sample(1.5, _blend), 15.0, 0.0001, "converted")
	buffer.clear()
	check(buffer.sample(1.0, _blend) == null, "cleared")


## Moving at 7 m/s with a 1 s hole in the data, drawn 0.1 s in the past.
func test_resume_after_stall() -> void:
	var buffer: SnapshotBuffer = SnapshotBuffer.new()
	var worst: float = 0.0
	for frame: int in 240:
		var now: float = frame / 60.0
		if frame % 3 == 0 and not (now > 1.0 and now < 2.0):
			buffer.push(now, now * 7.0)
		if now > 0.2:
			var shown: float = buffer.sample(now - 0.1, _blend)
			check(shown <= now * 7.0 + 0.001, "never ahead of the truth at %f" % now)
			if now < 1.2 or now > 2.2:
				worst = maxf(worst, absf(shown - (now - 0.1) * 7.0))
	check(worst < 0.25 * 7.0, "off by %f" % worst)


func test_does_not_grow_forever() -> void:
	var buffer: SnapshotBuffer = SnapshotBuffer.new()
	for i: int in 1000:
		buffer.push(i * 0.05, float(i))
	check(buffer.size() <= 64, "holds %d" % buffer.size())
