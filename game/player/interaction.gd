class_name Interaction
extends RefCounted
## Something a player can do right now with the use key.

var kind: StringName = &""
var ship: Ship = null
var prompt: String = ""
## The dropped item to pick up.
var target: int = 0


func _init(what: StringName = &"", on: Ship = null, words: String = "") -> void:
	kind = what
	ship = on
	prompt = words


## The closest named point within reach, or "" if there is none.
static func nearest(position: Vector3, points: Dictionary[StringName, Vector3], reach: float) -> StringName:
	var best: StringName = &""
	var best_distance: float = reach
	for title: StringName in points:
		var distance: float = position.distance_to(points[title])
		if distance <= best_distance:
			best_distance = distance
			best = title
	return best


static func find(player: Player, ships: Dictionary[int, Ship], ground: Ground) -> Interaction:
	var motor: PlayerMotor = player.motor
	if motor.mode == PlayerMotor.Mode.ABOARD:
		return _on_ship(player.id, motor)
	for ship: Ship in ships.values():
		if motor.can_climb(ship):
			return Interaction.new(&"ladder", ship, "Climb aboard")
	if motor.mode == PlayerMotor.Mode.LAND and motor.world_position().distance_to(ground.bell_position()) < 2.5:
		return Interaction.new(&"bell", null, "Ring the bell to call the ship back")
	return Interaction.new()


static func _on_ship(player: int, motor: PlayerMotor) -> Interaction:
	var ship: Ship = motor.ship
	if ship.state.wheel_holder == player:
		return Interaction.new(&"wheel", ship, "Let go of the wheel")
	var usable: Dictionary[StringName, Vector3] = {}
	for title: StringName in [&"wheel", &"sail", &"anchor"]:
		usable[title] = ship.layout.points[title]
	var state: ShipState = ship.state
	match nearest(motor.deck_position(), usable, Tuning.number("ship.wheel_reach")):
		&"wheel":
			if state.wheel_holder == 0:
				return Interaction.new(&"wheel", ship, "Take the wheel")
		&"sail":
			var words: String = "Set half sail" if state.sail < 0.25 else ("Set full sail" if state.sail < 0.75 else "Furl the sail")
			return Interaction.new(&"sail", ship, words)
		&"anchor":
			return Interaction.new(&"anchor", ship, "Raise the anchor" if state.anchored else "Drop the anchor")
	return Interaction.new()
