class_name TestCase
extends Node
## Base for test files. Every method named test_* runs on its own and may use await.
## Add "const REAL_TIME := true" to a file that needs the wall clock (networking);
## all others run as fast as the PC allows.

var failures: PackedStringArray = []


func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)


func near(actual: float, expected: float, tolerance: float, message: String) -> void:
	check(absf(actual - expected) <= tolerance,
			"%s: expected %s (within %s), got %s" % [message, expected, tolerance, actual])


func equal(actual: Variant, expected: Variant, message: String) -> void:
	check(typeof(actual) == typeof(expected) and actual == expected,
			"%s: expected %s, got %s" % [message, expected, actual])


## Runs before and after each test.
func before_each() -> void:
	pass


func after_each() -> void:
	pass


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Waits for a condition; returns false if it never came true.
func until(condition: Callable, seconds: float) -> bool:
	var deadline: float = seconds
	while deadline > 0.0:
		if condition.call():
			return true
		await get_tree().process_frame
		deadline -= get_process_delta_time()
	return condition.call()
