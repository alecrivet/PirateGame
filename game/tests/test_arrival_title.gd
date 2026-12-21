extends TestCase
## An island's name, shown on arriving.


func test_shows_on_arriving_and_not_again_until_well_away() -> void:
	var land: IslandGenerator = IslandGenerator.new(2)
	var map: IslandMap = land.map
	var island: Island = land.first_stop
	var title: ArrivalTitle = ArrivalTitle.new()
	var out: Vector2 = map.home.center.direction_to(island.center)
	var at: Callable = func(meters: float) -> Vector2: return island.center - out * (island.radius + meters)
	equal(title.step(map, at.call(60.0), 0.1), "", "still at sea")
	equal(title.step(map, at.call(20.0), 0.1), island.title, "arrived")
	equal(title.step(map, at.call(-10.0), Tuning.number("world.arrival_seconds") + 0.1), "", "gone after a while")
	equal(title.step(map, at.call(50.0), 0.1), "", "a little way off")
	equal(title.step(map, at.call(10.0), 0.1), "", "and back: nothing new")
	title.step(map, at.call(Tuning.number("world.arrival_leave") + 5.0), 0.1)
	equal(title.step(map, at.call(10.0), 0.1), island.title, "back from a long trip")
	title.free()
