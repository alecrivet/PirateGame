extends TestCase
## The view behind the main menu, on many worlds.

const SEEDS: int = 40


func test_the_camera_is_over_open_water_and_sees_the_ship() -> void:
	for world_seed: int in range(1, SEEDS + 1):
		var land: TerrainData = TerrainData.new(IslandGenerator.new(world_seed))
		var dock: Transform3D = land.generator.dock_transform()
		for swing: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var eye: Vector3 = dock * MenuView.eye(swing)
			var target: Vector3 = dock * MenuView.TARGET
			for step: int in 21:
				var at: Vector3 = eye.lerp(target, step / 20.0)
				var height: float = land.height(floori(at.x), floori(at.z))
				check(height < at.y - 1.0, "seed %d: land in the way, %d m high" % [world_seed, int(height)])
			check(land.height(floori(eye.x), floori(eye.z)) < 0.0, "seed %d: over water" % world_seed)
