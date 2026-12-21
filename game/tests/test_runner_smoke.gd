extends TestCase


func test_near_accepts_rounding() -> void:
	near(0.1 + 0.2, 0.3, 0.0001, "math")
