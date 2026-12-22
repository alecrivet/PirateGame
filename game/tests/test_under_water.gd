extends TestCase
## Going under water and coming back up.

const EYE: Vector2 = Vector2(300.4, 200.7)

var _ocean: Ocean
var _crossings: Array[bool] = []


func before_each() -> void:
	_ocean = Ocean.new()
	add_child(_ocean)
	_crossings.clear()
	_ocean.under_water.crossed.connect(func(under: bool) -> void: _crossings.append(under))


func after_each() -> void:
	_ocean.free()


## Puts the camera this far above the water that is drawn there.
func _look_from(above: float, time: float) -> void:
	_ocean.show_at(time, Vector3(EYE.x, Ocean.drawn_height(EYE, time) + above, EYE.y))


func test_the_water_is_drawn_in_steps_near_the_real_height() -> void:
	for i: int in 500:
		var at: Vector2 = Vector2(i * 3.7 - 900.0, i * -2.3)
		var time: float = i * 0.7
		var drawn: float = Ocean.drawn_height(at, time)
		equal(drawn, snappedf(drawn, Ocean.STEP), "a whole number of steps")
		equal(drawn, Ocean.drawn_height(at.floor() + Vector2(0.99, 0.01), time), "the same all over a square")
		near(drawn, WaveField.height(at.floor() + Vector2(0.5, 0.5), time), Ocean.STEP / 2.0 + 0.0001, "close to the real height")


func test_changes_exactly_at_the_surface() -> void:
	for i: int in 50:
		var time: float = i * 0.37
		_look_from(0.01, time)
		check(not _ocean.under_water.is_under, "just above the water at %s" % time)
		_look_from(-0.01, time)
		check(_ocean.under_water.is_under, "just below the water at %s" % time)


func test_says_so_once_each_way() -> void:
	for above: float in [5.0, 0.2, -0.2, -5.0, -0.1, 0.1, 5.0]:
		_look_from(above, 3.0)
	equal(_crossings, [true, false] as Array[bool], "in and out")


## A wave can cover part of the screen, so the water is there a little before the camera goes under. Each pixel decides.
func test_the_water_is_ready_before_the_camera_goes_under() -> void:
	_look_from(UnderWater.CLOSE + 0.1, 3.0)
	check(not _ocean.under_water.veil.visible, "nothing is drawn well above the water")
	_look_from(0.1, 3.0)
	check(_ocean.under_water.veil.visible, "drawn when close")
	_look_from(-8.0, 3.0)
	check(_ocean.under_water.veil.visible, "drawn below")
	var steepest: float = 0.0
	for i: int in 2000:
		var at: Vector2 = Vector2(i * 1.3, i * -0.7)
		for side: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
			steepest = maxf(steepest, absf(Ocean.drawn_height(at, 2.0) - Ocean.drawn_height(at + side, 2.0)))
	check(steepest + 0.1 <= UnderWater.CLOSE, "a square %s m higher could be on screen too early" % steepest)


func test_each_sea_has_its_own_things_drifting_in_it() -> void:
	var world: World = World.new()
	var sea: SeaBiomes = world.sea
	var under: UnderWater = UnderWater.new(sea)
	add_child(under)
	var camera: Camera3D = Camera3D.new()
	add_child(camera)
	var seen: Dictionary[StringName, bool] = {}
	for biome: SeaBiome in sea.biomes():
		var at: Vector2 = Vector2.ZERO
		while sea.amount(biome.id, at) < 1.0 or sea.biomes().any(func(b: SeaBiome) -> bool: return b != biome and sea.amount(b.id, at) > 0.0):
			at += Vector2(3.0, 1.0)
		camera.position = Vector3(at.x, -4.0, at.y)
		under.show_at(camera.position, 0.0)
		under.drift(camera)
		equal(under.drifting(), biome.drift, "in %s" % biome.id)
		for id: StringName in biome.drift:
			seen[id] = true
	equal(_plunges(under), 1, "one burst of bubbles for going under")
	# A camera bobbing at the surface still sees below it, so nothing may blink out.
	var before: Array[StringName] = under.drifting()
	camera.position.y = 0.05
	under.show_at(camera.position, 0.0)
	under.drift(camera)
	equal(under.drifting(), before, "just above the water")
	camera.position.y = 4.0
	under.show_at(camera.position, 0.0)
	under.drift(camera)
	equal(under.drifting(), [] as Array[StringName], "above water")
	check(seen.size() > SeaBiomeCatalog.plain().drift.size(), "seas differ")
	under.free()
	camera.free()
	world.free()


func _plunges(under: UnderWater) -> int:
	return under.find_children("Plunge*", "CPUParticles3D", true, false).size()


## Bubbles once flew up into the sky.
func test_nothing_that_floats_comes_out_of_the_water() -> void:
	var lowest: float = 0.0
	for wave: Vector4 in WaveField.shader_waves(0.0):
		lowest -= wave.z
	var floating: Array[StringName] = [UnderWater.PLUNGE]
	for water: SeaWater in [SeaBiomeCatalog.plain()] + SeaBiomeCatalog.biomes().values():
		floating.append_array(water.drift)
	for id: StringName in floating:
		var effect: CPUParticles3D = EffectCatalog.create(id)
		var highest: float = -INF
		for i: int in 21:
			var after: float = effect.lifetime * i / 20.0
			highest = maxf(highest, effect.initial_velocity_max * after + effect.gravity.y * after * after / 2.0)
		highest += -UnderWater.BELOW + effect.position.y + effect.emission_box_extents.y
		check(highest <= lowest, "%s gets up to %s m, and the lowest wave is at %s" % [id, highest, lowest])
		effect.free()


func test_light_reaches_the_water() -> void:
	for hour: float in [12.0, 0.0]:
		var look: DayLook = DayLook.at(hour)
		_ocean.light(look)
		for each: ShaderMaterial in [_ocean.material, _ocean.under_water.material]:
			equal(each.get_shader_parameter(&"to_light"), look.to_light(), "direction at %s" % hour)
			check((each.get_shader_parameter(&"shade_light") as Vector3).length() > 0.0, "light at %s" % hour)


func test_warm_colors_go_first_and_deeper_is_more() -> void:
	var plain: Array[Color] = SeaColors.new(SeaBiomes.plain()).at(EYE)
	equal(UnderWater.tint_of(plain, 0.0), Color.WHITE, "nothing is lost at the surface, so nothing jumps there")
	var last: Color = Color.WHITE
	for depth: int in range(1, 12):
		var color: Color = UnderWater.tint_of(plain, depth)
		check(color.r < last.r and color.g < last.g and color.b == 1.0, "%d m down: %s" % [depth, color])
		check(color.r < color.g, "red goes before green")
		last = color
	var tints: Array[Color] = []
	_ocean.under_water.tinted.connect(func(color: Color) -> void: tints.append(color))
	for above: float in [5.0, -4.0, -4.0, 5.0, 6.0]:
		_look_from(above, 3.0)
	equal(tints.size(), 2, "told only when it changes")
	equal(tints[1], Color.WHITE, "all light above water")
