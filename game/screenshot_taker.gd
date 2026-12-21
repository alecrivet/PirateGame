class_name ScreenshotTaker
extends Node
## Waits until loading is done, saves one picture to the path in --shot, then quits.

## Anything still loading adds itself to this group and leaves it when ready.
const LOADING_GROUP: StringName = &"loading"
const SETTLE_FRAMES: int = 20
const GIVE_UP_SECONDS: float = 30.0


func _ready() -> void:
	var camera: Camera3D = Camera3D.new()
	camera.far = 4000.0
	add_child(camera)
	if Options.has("at"):
		var from: Vector3 = Options.vector("at", Vector3(0, 10, 20))
		camera.look_at_from_position(from, Options.vector("look", Vector3.ZERO))
		camera.make_current()
	var started: int = Time.get_ticks_msec()
	var calm_frames: int = 0
	while calm_frames < SETTLE_FRAMES:
		await get_tree().process_frame
		if Options.has("at"):
			camera.make_current()
		calm_frames = 0 if get_tree().has_group(LOADING_GROUP) else calm_frames + 1
		if Time.get_ticks_msec() - started > GIVE_UP_SECONDS * 1000.0:
			printerr("Screenshot: still loading after %d seconds" % int(GIVE_UP_SECONDS))
			get_tree().quit(1)
			return
	await RenderingServer.frame_post_draw
	var error: Error = get_viewport().get_texture().get_image().save_png(Options.text("shot"))
	get_tree().quit(0 if error == OK else 1)
