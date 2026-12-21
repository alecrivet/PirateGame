extends TestCase
## The simulated voyage from the dock to island two, with the game's own rules.

const VOYAGE: GDScript = preload("res://sim/voyage_scenario.gd")


func after_each() -> void:
	Tuning.reload()


func test_sails_to_island_two_and_anchors_there() -> void:
	var results: Dictionary = SimMain.run_once(VOYAGE, 1, {})
	equal(results["arrived"], true, "arrived")
	equal(results["stuck"], false, "stuck")
	equal(results["groundings"], 0, "groundings")
	# About 300 m at up to 10 m/s, plus getting under way and stopping.
	check(results["seconds"] > 30.0 and results["seconds"] < 120.0, "took %s s" % results["seconds"])


func test_same_seed_gives_the_same_voyage() -> void:
	equal(SimMain.run_once(VOYAGE, 4, {}), SimMain.run_once(VOYAGE, 4, {}), "seed 4 twice")


func test_a_slower_ship_takes_longer() -> void:
	var normal: float = SimMain.run_once(VOYAGE, 2, {})["seconds"]
	var slow: float = SimMain.run_once(VOYAGE, 2, {"ship.max_speed": 5.0})["seconds"]
	check(slow > normal * 1.4, "%s s became %s s" % [normal, slow])


func test_ends_at_anchor_in_clear_water_near_the_first_stop() -> void:
	var voyage: Scenario = VOYAGE.new()
	voyage.run(3, {})
	var ship: ShipState = voyage.ship
	check(ship.anchored and ship.sail == 0.0 and ship.speed < 0.2, "lies still at anchor")
	var land: IslandGenerator = IslandGenerator.new(3)
	var ahead: Vector2 = ship.position.direction_to(land.first_stop.center)
	var ashore: bool = range(1, 81).any(func(away: int) -> bool:
		var spot: Vector2 = ship.position + ahead * away
		return land.height(floori(spot.x), floori(spot.y)) > 0)
	check(ashore, "land is within 80 m, even with ice off the beach")


func test_crew_frees_a_grounded_ship_and_carries_on() -> void:
	var voyage: Scenario = VOYAGE.new()
	voyage.begin(1, {})
	voyage.ship.position += voyage.ship.forward() * 60.0
	voyage.ship.aground = true
	var steps: int = 0
	while voyage.step(1.0 / 60.0) and steps < 60 * 300:
		steps += 1
	var results: Dictionary = voyage.report()
	equal(results["groundings"], 1, "groundings")
	equal(results["arrived"], true, "arrived")
	equal(results["stuck"], false, "stuck")
