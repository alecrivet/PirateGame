extends TestCase

const SQUARES: Array[float] = [Ocean.NEAR_SQUARE, Ocean.FAR_SQUARE]
## Share of its width that the shader counts on around the camera: FADE_END in ocean.gdshader.
const REACH: float = 0.4
## The color of water halfway up a wave.
const MIDDLE: int = 2

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _world: World
var _colors: SeaColors


func before_each() -> void:
	_random.seed = 5
	_world = World.new()
	_colors = SeaColors.new(_world.sea)


func after_each() -> void:
	_world.free()


func _place(reach: float) -> Vector2:
	return Vector2(_random.randf_range(-reach, reach), _random.randf_range(-reach, reach))


## Moves the camera here and waits for the map to catch up.
func _follow(chart: SeaChart, eye: Vector2) -> void:
	chart.follow(eye)
	while chart.is_busy():
		chart.take()
		OS.delay_msec(1)


## What the graphics card shows at a place: a blend of the four nearest squares.
func _shown(layer: Image, chart: SeaChart, at: Vector2) -> Color:
	var spot: Vector2 = (at - chart.corner) / chart.square - Vector2(0.5, 0.5)
	var first: Vector2i = Vector2i(spot.floor())
	var part: Vector2 = spot - spot.floor()
	var top: Color = layer.get_pixelv(first).lerp(layer.get_pixelv(first + Vector2i(1, 0)), part.x)
	var bottom: Color = layer.get_pixelv(first + Vector2i(0, 1)).lerp(layer.get_pixelv(first + Vector2i(1, 1)), part.x)
	return top.lerp(bottom, part.y)


## Ships slow down by SeaBiomes.amount(), so the edge that players see must be in the same place.
func test_shows_the_real_sea_to_within_a_few_meters() -> void:
	var chart: SeaChart = SeaChart.new(_colors, Ocean.NEAR_SQUARE)
	_follow(chart, Vector2(300.0, -200.0))
	var layer: Image = chart.draw(chart.corner)[MIDDLE]
	var wrong: int = 0
	for i: int in 1000:
		var at: Vector2 = Vector2(300.0, -200.0) + _place(600.0)
		var shown: Color = _shown(layer, chart, at)
		var low: Color = _colors.at(at)[MIDDLE]
		var high: Color = low
		for x: int in range(-3, 4):
			for z: int in range(-3, 4):
				var near_by: Color = _colors.at(at + Vector2(x, z))[MIDDLE]
				low = Color(minf(low.r, near_by.r), minf(low.g, near_by.g), minf(low.b, near_by.b))
				high = Color(maxf(high.r, near_by.r), maxf(high.g, near_by.g), maxf(high.b, near_by.b))
		for part: int in 3:
			if shown[part] < low[part] - 0.02 or shown[part] > high[part] + 0.02:
				wrong += 1
				break
	check(wrong <= 10, "%d of 1000 places look more than 3 m off" % wrong)


## Otherwise the water would change color whenever the map moved, up close or, through the mipmaps, far away.
func test_moving_the_map_changes_nothing_on_it() -> void:
	for square: float in SQUARES:
		var chart: SeaChart = SeaChart.new(_colors, square)
		_follow(chart, Vector2.ZERO)
		var before: Vector2 = chart.corner
		var old: Image = chart.draw(before)[MIDDLE]
		_follow(chart, Vector2(square * SeaChart.STEP, 0.0))
		var moved: int = roundi((chart.corner.x - before.x) / square)
		equal(moved, SeaChart.STEP, "squares moved")
		var new: Image = chart.draw(chart.corner)[MIDDLE]
		for level: int in range(0, 6):
			var old_level: Image = _mipmap(old, level)
			var new_level: Image = _mipmap(new, level)
			var shift: int = moved >> level
			var different: int = 0
			for x: int in old_level.get_width() - shift:
				for z: int in old_level.get_height():
					different += int(old_level.get_pixel(x + shift, z) != new_level.get_pixel(x, z))
			equal(different, 0, "%s m squares, mipmap %d: places that changed" % [square, level])


func _mipmap(image: Image, level: int) -> Image:
	var size: int = SeaChart.SIZE >> level
	var from: int = image.get_mipmap_offset(level)
	return Image.create_from_data(size, size, false, image.get_format(), image.get_data().slice(from, from + size * size * 4))


func test_reaches_far_enough_around_the_camera() -> void:
	for square: float in SQUARES:
		var chart: SeaChart = SeaChart.new(SeaColors.new(SeaBiomes.plain()), square)
		var eye: Vector2 = _place(3000.0)
		for step: int in 15:
			eye += _place(400.0)
			_follow(chart, eye)
			var room: Vector2 = (eye - chart.corner).min(chart.corner + Vector2.ONE * chart.width() - eye)
			check(minf(room.x, room.y) >= REACH * chart.width(), "%s m squares: only %s m around the camera" % [square, room])
	var camera: CameraRig = CameraRig.new()
	check(REACH * SeaChart.SIZE * Ocean.FAR_SQUARE >= camera.far, "reaches as far as a player can see")
	camera.free()


func test_small_moves_back_and_forth_do_not_redraw_it() -> void:
	var chart: SeaChart = SeaChart.new(_colors, Ocean.NEAR_SQUARE)
	_follow(chart, Vector2.ZERO)
	var edge: float = 0.0
	while not chart.is_busy():
		edge += 1.0
		chart.follow(Vector2(edge, 0.0))
	_follow(chart, Vector2(edge, 0.0))
	for back: float in [-1.0, -10.0, -50.0, 1.0]:
		chart.follow(Vector2(edge + back, 0.0))
		check(not chart.is_busy(), "redraws after moving %s m" % back)
