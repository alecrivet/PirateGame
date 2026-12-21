class_name Boarding
extends RefCounted
## Decides when a player changes between land, water and a ship.

const SWIM_DEPTH: float = 1.2
## Shallower than SWIM_DEPTH, so waves on a beach don't make players flicker between the two.
const WADE_DEPTH: float = 1.0
const LEAVE_DISTANCE: float = 3.0


static func decide(current: PlayerMotor.Mode, probe: BoardingProbe) -> PlayerMotor.Mode:
	if probe.took_ladder:
		return PlayerMotor.Mode.LADDER
	if current == PlayerMotor.Mode.LADDER:
		return current
	var on_deck: bool = probe.deck_gap <= 0.0
	var on_land: bool = probe.land_gap <= 0.0
	# When both were passed in the same moment, the higher one was hit first.
	if not probe.rising and on_deck and probe.deck_gap <= probe.land_gap:
		return PlayerMotor.Mode.ABOARD
	var depth: float = -probe.water_gap
	if current == PlayerMotor.Mode.SWIM:
		return PlayerMotor.Mode.LAND if on_land and depth < WADE_DEPTH else current
	if depth > SWIM_DEPTH:
		return PlayerMotor.Mode.SWIM
	if not probe.rising and on_land:
		return PlayerMotor.Mode.LAND
	if current == PlayerMotor.Mode.ABOARD and probe.outside_distance > LEAVE_DISTANCE:
		return PlayerMotor.Mode.LAND
	return current
