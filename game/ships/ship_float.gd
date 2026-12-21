class_name ShipFloat
extends RefCounted
## Places a ship on the waves. Every PC works this out itself from the ship's state and the shared time.

const HALF_LENGTH: float = 5.0
const HALF_WIDTH: float = 2.0


static func pose(state: ShipState, time: float) -> Transform3D:
	var ahead: Vector2 = state.forward()
	var right: Vector2 = Vector2(-ahead.y, ahead.x)
	var bow: float = WaveField.height(state.position + ahead * HALF_LENGTH, time)
	var stern: float = WaveField.height(state.position - ahead * HALF_LENGTH, time)
	var starboard: float = WaveField.height(state.position + right * HALF_WIDTH, time)
	var port: float = WaveField.height(state.position - right * HALF_WIDTH, time)
	var pitch: float = atan2(bow - stern, HALF_LENGTH * 2.0)
	var roll: float = atan2(starboard - port, HALF_WIDTH * 2.0)
	var tilt: Vector2 = Vector2(pitch, roll).limit_length(deg_to_rad(Tuning.number("ship.max_tilt_degrees")))
	var basis: Basis = Basis(Vector3.UP, -state.heading) * Basis(Vector3.RIGHT, tilt.x) * Basis(Vector3.BACK, tilt.y)
	return Transform3D(basis, Vector3(state.position.x, (bow + stern + starboard + port) / 4.0, state.position.y))
