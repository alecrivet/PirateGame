extends SceneTree
## Draws the game's own land from above. Run it with tools/world_map.py.
## Arguments after "--": output folder, meters for each pixel of the whole map, then seeds.

## Meters across one picture of an island, and pixels.
const CLOSE: float = 560.0
const PANEL: int = 280
## Height of the outline under each island, in pixels, at the same scale.
const OUTLINE: int = 90
const GAP: int = 6
const DEEP: Color = Color("12405F")
const SHALLOW: Color = Color("3C8CA8")
const PAPER: Color = Color("EEE4CA")

var _pixels: PackedColorArray = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in range(2, args.size()):
		var land: IslandGenerator = IslandGenerator.new(args[i].to_int())
		_describe(land, args[i])
		_draw_world(land, args[1].to_float()).save_png("%s/world-%s.png" % [args[0], args[i]])
		_draw_kinds(land).save_png("%s/islands-%s.png" % [args[0], args[i]])
	quit()


func _describe(land: IslandGenerator, world_seed: String) -> void:
	var counts: Dictionary[StringName, int] = {}
	for island: Island in land.map.islands:
		counts[island.kind.id] = counts.get(island.kind.id, 0) + 1
	print("Seed %s: %d islands %s, the dock faces %s" % [world_seed, land.map.islands.size(), counts, land.first_stop.title])


func _draw_world(land: IslandGenerator, pixel: float) -> Image:
	var size: int = int(2.0 * Tuning.number("world.radius") / pixel)
	return _draw(land, Vector2.ZERO, size, pixel)


## The largest island of each kind, from above and as a black outline seen from the south.
func _draw_kinds(land: IslandGenerator) -> Image:
	var kinds: Array[IslandKind] = IslandCatalog.main().kinds.values()
	var sheet: Image = Image.create_empty(kinds.size() * (PANEL + GAP) - GAP, PANEL + GAP + OUTLINE, false, Image.FORMAT_RGB8)
	sheet.fill(PAPER)
	for i: int in kinds.size():
		var best: Island = null
		for island: Island in land.map.islands:
			if island.kind == kinds[i] and (best == null or island.radius > best.radius):
				best = island
		if best == null:
			continue
		var left: int = i * (PANEL + GAP)
		var pixel: float = CLOSE / PANEL
		sheet.blit_rect(_draw(land, best.center, PANEL, pixel), Rect2i(0, 0, PANEL, PANEL), Vector2i(left, 0))
		var tops: PackedInt32Array = []
		tops.resize(PANEL)
		var measure: Callable = func(x: int) -> void:
			for z: int in range(0, PANEL):
				tops[x] = maxi(tops[x], land.height(
						floori(best.center.x + (x - PANEL / 2.0) * pixel), floori(best.center.y + (z - PANEL / 2.0) * pixel)))
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(measure, PANEL))
		for x: int in PANEL:
			var tall: int = mini(int(tops[x] / pixel), OUTLINE)
			sheet.fill_rect(Rect2i(left + x, PANEL + GAP + OUTLINE - tall, 1, tall), Color.BLACK)
	return sheet


func _draw(land: IslandGenerator, middle: Vector2, size: int, pixel: float) -> Image:
	_pixels.resize(size * size)
	var row: Callable = func(v: int) -> void:
		for u: int in size:
			var x: int = floori(middle.x + (u - size / 2.0) * pixel)
			var z: int = floori(middle.y + (v - size / 2.0) * pixel)
			_pixels[v * size + u] = _color(land, x, z)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(row, size))
	var image: Image = Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	for v: int in size:
		for u: int in size:
			image.set_pixel(u, v, _pixels[v * size + u])
	return image


func _color(land: IslandGenerator, x: int, z: int) -> Color:
	var height: int = land.height(x, z)
	if height <= 0:
		return SHALLOW.lerp(DEEP, clampf(-height / Tuning.number("world.sea_depth"), 0.0, 1.0))
	var light: float = 1.0 + clampf(0.09 * (height - land.height(x - 2, z - 2)), -0.35, 0.3)
	var color: Color = land.colors(x, z, land.surface(x, z))[0]
	return Color(color.r * light, color.g * light, color.b * light).clamp()
