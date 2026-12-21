class_name SailFlap
extends RefCounted
## Decides when a sail should be heard: once each time it starts to move after resting.
## It only watches how far the sail is up, so every PC hears it without any extra messages.

var _rest: float = Tuning.number("sound.sail_rest_seconds")
## Below 0 until the sail is first seen.
var _last: float = -1.0
var _still_for: float = 0.0


## Call every frame with how far up the sail is. Returns true when it should flap.
func starts(sail: float, delta: float) -> bool:
	var moved: bool = _last >= 0.0 and not is_equal_approx(sail, _last)
	_last = sail
	if not moved:
		_still_for += delta
		return false
	var rested: bool = _still_for >= _rest
	_still_for = 0.0
	return rested
