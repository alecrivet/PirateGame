class_name SlotView
extends Panel
## One slot on screen. Shows a stack, and turns the mouse into requests.

## Shift+click.
signal sent(slot: SlotView)
## Right-click.
signal split(slot: SlotView)
## A stack was dragged here from another slot.
signal received(from: SlotView, to: SlotView)

const SIZE: float = 58.0

## ItemWorld.BACKPACK or a ship.
var where: int
var index: int
var stack: ItemStack = null

var _icon: TextureRect = TextureRect.new()
var _count: Label = Label.new()
var _box: StyleBoxFlat = StyleBoxFlat.new()


func _init(place: int, number: int) -> void:
	where = place
	index = number
	custom_minimum_size = Vector2(SIZE, SIZE)
	_box.bg_color = Color(0.09, 0.07, 0.06, 0.75)
	_box.set_corner_radius_all(4)
	_box.set_border_width_all(2)
	add_theme_stylebox_override("panel", _box)
	choose(false)
	_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)
	_count.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 4)
	_count.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_count.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_count.add_theme_font_size_override("font_size", 15)
	_count.add_theme_constant_override("outline_size", 6)
	_count.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	add_child(_count)


func display(held: ItemStack, icons: ItemIcons) -> void:
	stack = held
	_icon.texture = icons.icon(held.kind) if held != null else null
	_count.text = str(held.count) if held != null and held.count > 1 else ""
	tooltip_text = _words() if held != null else ""


## Marks the slot in hand.
func choose(chosen: bool) -> void:
	_box.border_color = Color(1.0, 0.82, 0.35) if chosen else Color(0.45, 0.34, 0.22, 0.9)


func _words() -> String:
	var kind: ItemKind = ItemCatalog.kind(stack.kind)
	var weight: String = "Weighs %s" % String.num(stack.weight(), 1)
	return "%s (%s)\n%s\n%s" % [kind.title, kind.category, kind.about, weight]


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed or stack == null:
		return
	if click.button_index == MOUSE_BUTTON_LEFT and click.shift_pressed:
		sent.emit(self)
		accept_event()
	elif click.button_index == MOUSE_BUTTON_RIGHT:
		split.emit(self)
		accept_event()


func _get_drag_data(_at: Vector2) -> Variant:
	if stack == null:
		return null
	var picture: TextureRect = TextureRect.new()
	picture.texture = _icon.texture
	picture.size = Vector2(SIZE, SIZE)
	picture.position = -picture.size / 2.0
	var holder: Control = Control.new()
	holder.add_child(picture)
	set_drag_preview(holder)
	return self


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is SlotView and data != self


func _drop_data(_at: Vector2, data: Variant) -> void:
	received.emit(data as SlotView, self)
