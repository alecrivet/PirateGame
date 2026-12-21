class_name StepClock
extends RefCounted
## Game time for things that move in fixed steps. After a slow frame several steps run at once, so the
## real time between them says nothing about how far things moved. This ticks evenly instead.

## Farther than this from the real time (s), such as after a freeze, it jumps there.
const TOO_FAR: float = 0.1
## Otherwise it closes in on the real time by this share a second, changing its pace by at most MAX_DRIFT.
const PULL: float = 2.0
const MAX_DRIFT: float = 0.05

var _time: float = -INF


## Call once per step, with the time it really is. Returns the time to stamp the step with.
func advance(delta: float, real: float) -> float:
	_time += delta
	var behind: float = real - _time
	if absf(behind) > TOO_FAR:
		_time = real
	else:
		_time += clampf(behind * PULL, -MAX_DRIFT, MAX_DRIFT) * delta
	return _time
