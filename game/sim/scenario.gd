class_name Scenario
extends RefCounted
## Base for everything tools/simulate.py can run. "simulate.py voyage" runs sim/voyage_scenario.gd.
## Most scenarios fill in begin, step, report and limits. One that has no use for steps of time
## can replace run instead.
##
## The same seed and options must always give the same results, so use a RandomNumberGenerator
## seeded with run_seed, and keep nothing in static variables, which outlive the run.

const STEPS_PER_SECOND: int = 60
## A run that is still going after this many simulated seconds is stopped.
const TIME_LIMIT: int = 600


## Runs once and returns plain numbers, true or false, and text, all in one flat list.
## "arrived" is always there, and false marks the run as failed.
func run(run_seed: int, options: Dictionary) -> Dictionary:
	begin(run_seed, options)
	var steps: int = 0
	var going: bool = true
	while going and steps < TIME_LIMIT * STEPS_PER_SECOND:
		going = step(1.0 / STEPS_PER_SECOND)
		steps += 1
	var results: Dictionary = {"seconds": float(steps) / STEPS_PER_SECOND, "arrived": true}
	results.merge(report(), true)
	if going:
		results["arrived"] = false
	return results


## Allowed low and high for summary numbers, such as {"arrived.mean": Vector2(0.99, 1.0)}.
## The summary has mean, median, p5 and p95 of every number a run returns; true counts as 1.
## Use INF or -INF to leave one side open.
func limits() -> Dictionary[String, Vector2]:
	return {}


## Sets up the run. Options holds what --set changed, which Tuning already knows about.
func begin(_run_seed: int, _options: Dictionary) -> void:
	pass


## Moves time forward. Returns true while there is more to do, so a script error ends the run.
func step(_delta: float) -> bool:
	return false


## What to add to the results: "seconds" and "arrived" are filled in unless given here.
func report() -> Dictionary:
	return {}
