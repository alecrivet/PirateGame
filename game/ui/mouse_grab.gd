class_name MouseGrab
extends RefCounted
## Whether the game holds the mouse, to look around with. While it's free, it belongs to a menu.
## Godot can't hold the mouse without a window, so there it is only remembered. That lets tests play the game.

static var _remembered: bool = false


static func is_held() -> bool:
	return _remembered if _has_no_window() else Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


static func hold() -> void:
	_set_held(true)


static func release() -> void:
	_set_held(false)


static func _set_held(now: bool) -> void:
	_remembered = now
	if not _has_no_window():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if now else Input.MOUSE_MODE_VISIBLE


static func _has_no_window() -> bool:
	return DisplayServer.get_name() == "headless"
