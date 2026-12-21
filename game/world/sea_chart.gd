class_name SeaChart
extends RefCounted
## A picture of the water's colors around the camera, for ocean.gdshader. It has a layer for each of the five colors.
## Another thread draws it, because that takes far longer than a frame, and draws the next one before the camera
## gets near its edge. Its squares lie on a grid that never moves, so a new picture looks the same as the old one.

## Squares along each side.
const SIZE: int = 256
## Squares it moves at a time. A power of two, so that its mipmaps don't move either: those of up to 32 squares wide.
const STEP: int = 32
## Squares the camera may be from the middle before it moves. More than half a step, so going back and forth
## doesn't redraw it. This leaves 0.4 of its width around the camera, which the shader counts on.
const SLACK: int = 24


class Job:
	var task: int
	var corner: Vector2
	var texture: Texture2DArray = Texture2DArray.new()

	func run(chart: SeaChart) -> void:
		texture.create_from_images(chart.draw(corner))


## Width of a square in meters.
var square: float
## Null until the first one is drawn.
var texture: Texture2DArray = null
## The world x and z where it starts.
var corner: Vector2

var _colors: SeaColors
var _job: Job = null


func _init(colors: SeaColors, square_: float) -> void:
	_colors = colors
	square = square_


## In meters.
func width() -> float:
	return SIZE * square


func is_busy() -> bool:
	return _job != null


## Starts drawing a new one if the camera has gone too far. Call it every frame, then take().
func follow(eye: Vector2) -> void:
	var off: Vector2 = (eye - corner - Vector2.ONE * width() / 2.0).abs()
	if _job != null or (texture != null and maxf(off.x, off.y) <= SLACK * square):
		return
	_job = Job.new()
	_job.corner = (eye / (STEP * square)).round() * STEP * square - Vector2.ONE * width() / 2.0
	_job.task = WorkerThreadPool.add_task(_job.run.bind(self), false, "Draw sea chart")


## True if there is a new one to show. Only the first is worth waiting for, since there's nothing to show without it.
func take() -> bool:
	if _job == null or (texture != null and not WorkerThreadPool.is_task_completed(_job.task)):
		return false
	finish()
	return true


## Waits for whatever is being drawn. Call this before throwing it away.
func finish() -> void:
	if _job == null:
		return
	WorkerThreadPool.wait_for_task_completion(_job.task)
	texture = _job.texture
	corner = _job.corner
	_job = null


## The picture that starts at this world x and z. Safe on any thread.
func draw(from: Vector2) -> Array[Image]:
	var layers: Array[Image] = []
	for i: int in SeaBiomeCatalog.COLORS:
		layers.append(Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8))
	for x: int in SIZE:
		for z: int in SIZE:
			var colors: Array[Color] = _colors.at(from + (Vector2(x, z) + Vector2(0.5, 0.5)) * square)
			for i: int in layers.size():
				layers[i].set_pixel(x, z, colors[i])
	for layer: Image in layers:
		layer.generate_mipmaps()
	return layers
