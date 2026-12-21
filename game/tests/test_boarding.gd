extends TestCase

const Mode = PlayerMotor.Mode


## A probe with nothing nearby. Each gap is how far the feet are above that surface; negative means past it.
func _probe(changes: Dictionary = {}) -> BoardingProbe:
	var probe: BoardingProbe = BoardingProbe.new()
	for key: String in changes:
		probe.set(key, changes[key])
	return probe


func test_jumping_on_deck_stays_aboard() -> void:
	equal(Boarding.decide(Mode.ABOARD, _probe({"deck_gap": 1.0, "rising": true})), Mode.ABOARD, "going up")
	equal(Boarding.decide(Mode.ABOARD, _probe({"deck_gap": 0.5})), Mode.ABOARD, "coming down")


func test_landing_on_the_dock_leaves_the_ship() -> void:
	equal(Boarding.decide(Mode.ABOARD, _probe({"land_gap": -0.02})), Mode.LAND, "mode")


func test_dropping_onto_the_deck_boards() -> void:
	equal(Boarding.decide(Mode.LAND, _probe({"deck_gap": -0.02})), Mode.ABOARD, "mode")


func test_higher_surface_wins() -> void:
	equal(Boarding.decide(Mode.ABOARD, _probe({"land_gap": -0.2, "deck_gap": -0.05})), Mode.LAND, "dock is higher")
	equal(Boarding.decide(Mode.LAND, _probe({"land_gap": -0.05, "deck_gap": -0.2})), Mode.ABOARD, "deck is higher")


func test_passing_a_surface_on_the_way_up_does_nothing() -> void:
	equal(Boarding.decide(Mode.LAND, _probe({"deck_gap": -0.1, "rising": true})), Mode.LAND, "mode")


func test_deep_water_means_swimming() -> void:
	equal(Boarding.decide(Mode.ABOARD, _probe({"water_gap": -1.3})), Mode.SWIM, "fell overboard")
	equal(Boarding.decide(Mode.LAND, _probe({"water_gap": -1.3, "land_gap": 0.0})), Mode.SWIM, "waded too deep")


func test_shallow_water_means_walking() -> void:
	equal(Boarding.decide(Mode.LAND, _probe({"water_gap": -1.1, "land_gap": 0.0})), Mode.LAND, "still wading")
	equal(Boarding.decide(Mode.SWIM, _probe({"water_gap": -1.1, "land_gap": 0.0})), Mode.SWIM, "still swimming")
	equal(Boarding.decide(Mode.SWIM, _probe({"water_gap": -0.9, "land_gap": 0.0})), Mode.LAND, "reached the beach")
	equal(Boarding.decide(Mode.SWIM, _probe({"water_gap": -0.9})), Mode.SWIM, "a wave dips but the bottom is far")


func test_far_from_the_ship_leaves_it() -> void:
	equal(Boarding.decide(Mode.ABOARD, _probe({"outside_distance": 3.5})), Mode.LAND, "mode")
	equal(Boarding.decide(Mode.ABOARD, _probe({"outside_distance": 1.0})), Mode.ABOARD, "beside it")


func test_ladder() -> void:
	equal(Boarding.decide(Mode.SWIM, _probe({"took_ladder": true, "water_gap": -1.3})), Mode.LADDER, "mode")
