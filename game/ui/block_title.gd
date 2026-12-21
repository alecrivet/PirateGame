class_name BlockTitle
extends TextureRect
## Big words built from blocks that ride the waves. Any text works, because it's drawn from the game's font.

const SHADER: Shader = preload("res://ui/block_title.gdshader")
## Letters are drawn this tall, in blocks, and then enlarged.
const LETTER_BLOCKS: int = 20
## Blocks left free around the words, for the waves and the shadow.
const ROOM: int = 4


func _init(words: String, block_size: float) -> void:
	var label: Label = Label.new()
	label.text = words
	label.position = Vector2(ROOM, ROOM)
	label.add_theme_font_size_override("font_size", LETTER_BLOCKS)
	label.add_theme_constant_override("outline_size", 1)
	label.add_theme_color_override("font_outline_color", Color.WHITE)
	var view: SubViewport = SubViewport.new()
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	# Not the label's own size: it isn't on screen yet, so it doesn't know its font.
	var room: Vector2 = ThemeDB.fallback_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTER_BLOCKS)
	view.size = Vector2i(room.ceil()) + Vector2i.ONE * ROOM * 2
	view.add_child(label)
	add_child(view)
	texture = view.get_texture()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	custom_minimum_size = Vector2(view.size) * block_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = SHADER
	look.set_shader_parameter(&"face", Look.GOLD)
	look.set_shader_parameter(&"side", Look.TRIM)
	material = look
