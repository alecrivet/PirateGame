extends Scenario
## A made-up scenario for testing the simulator: a dot crosses the water at an uneven speed.

## These seeds fail on purpose. tools/test_simulate.py uses them.
const BROKEN_SEED: int = 999999
const MISUSED_SEED: int = 888888

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _left: float = 0.0


func limits() -> Dictionary[String, Vector2]:
	return {"arrived.mean": Vector2(0.99, 1.0), "seconds.median": Vector2(10.0, INF)}


func begin(run_seed: int, _options: Dictionary) -> void:
	_rng.seed = run_seed
	_left = Tuning.number("world.island_distance") * _rng.randf_range(0.8, 1.2)
	if run_seed == BROKEN_SEED:
		var nothing: Dictionary = {}
		_left = nothing["missing"]
	if run_seed == MISUSED_SEED:
		_left = Tuning.number("ship.wings")


func step(delta: float) -> bool:
	_left -= Tuning.number("ship.max_speed") * _rng.randf_range(0.5, 1.5) * delta
	return _left > 0.0
