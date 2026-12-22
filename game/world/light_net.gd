class_name LightNet
extends SubViewport
## Draws the moving net of light that waves throw, all its moments side by side, once. See light_net.gdshaderinc.

const SHADER: Shader = preload("res://world/light_net.gdshader")
## Must be TILE times MOMENTS_ACROSS.
const SIZE: int = 960


func _init() -> void:
	size = Vector2i(SIZE, SIZE)
	disable_3d = true
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var picture: ColorRect = ColorRect.new()
	picture.size = size
	picture.material = ShaderMaterial.new()
	(picture.material as ShaderMaterial).shader = SHADER
	add_child(picture)
