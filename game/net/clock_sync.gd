class_name ClockSync
extends RefCounted
## Works out how far the host's clock is ahead of this PC's, from ping times.
## The quickest of the recent pings is the most trustworthy, because it waited the least on the way.

const KEPT_SAMPLES: int = 10
## Corrections speed up or slow down the clock by at most this share, so nothing visibly jumps.
const MAX_DRIFT: float = 0.05

## Each entry is (round trip, offset).
var _samples: Array[Vector2] = []
var _target: float = 0.0
var _offset: float = 0.0
var _delay: float = 0.0


## All times in seconds: when the ping left, the host's clock when it answered, when the answer arrived.
func add_sample(sent: float, host_time: float, received: float) -> void:
	var round_trip: float = received - sent
	var first: bool = _samples.is_empty()
	_samples.append(Vector2(round_trip, host_time - (sent + received) / 2.0))
	if _samples.size() > KEPT_SAMPLES:
		_samples.pop_front()
	var best: Vector2 = _samples[0]
	for sample: Vector2 in _samples:
		if sample.x < best.x:
			best = sample
	_target = best.y
	if first:
		_offset = _target
		_delay = round_trip / 2.0
	else:
		_delay = lerpf(_delay, round_trip / 2.0, 0.2)


func advance(delta: float) -> void:
	_offset = move_toward(_offset, _target, delta * MAX_DRIFT)


## Add this to the local clock to get the host's.
func offset() -> float:
	return _offset


## Typical time a message takes to arrive.
func one_way_delay() -> float:
	return _delay


func is_ready() -> bool:
	return not _samples.is_empty()
