class_name SnapshotBuffer
extends RefCounted
## Turns a few updates a second into smooth motion by blending between the two around a moment.

const KEPT: int = 64
## With no newer data, keep moving this long before holding still.
const CARRY_ON: float = 0.25

var _times: Array[float] = []
var _values: Array[Variant] = []


func push(time: float, value: Variant) -> void:
	var index: int = _times.bsearch(time)
	if index < _times.size() and is_equal_approx(_times[index], time):
		_values[index] = value
		return
	_times.insert(index, time)
	_values.insert(index, value)
	if _times.size() > KEPT:
		_times.pop_front()
		_values.pop_front()


## blend is func(a, b, weight: float). A weight above 1 means carrying on past b.
func sample(time: float, blend: Callable) -> Variant:
	var count: int = _times.size()
	if count == 0:
		return null
	if count == 1 or time <= _times[0]:
		return _values[0]
	var after: int = clampi(_times.bsearch(time), 1, count - 1)
	var from: float = _times[after - 1]
	var to: float = _times[after]
	var at: float = minf(time, to + CARRY_ON)
	return blend.call(_values[after - 1], _values[after], (at - from) / (to - from))


## Rewrites every stored value, such as when someone steps onto a ship and positions become deck-relative.
func map_values(convert: Callable) -> void:
	for i: int in _values.size():
		_values[i] = convert.call(_values[i])


func clear() -> void:
	_times.clear()
	_values.clear()


func size() -> int:
	return _times.size()
