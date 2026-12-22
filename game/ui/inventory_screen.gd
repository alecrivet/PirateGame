class_name InventoryScreen
extends CanvasLayer
## The hotbar, always in view, and the backpack with an open hold beside it.
## It only shows what ItemWorld says and asks it for changes.

## The backpack was opened or closed.
signal toggled(now: bool)

const COLUMNS: int = 8
const NONE: int = -1

var game: Game
## The hotbar slot in hand.
var chosen: int = 0
var is_open: bool = false
## The ship whose hold is open, or NONE.
var open_hold: int = NONE

var _icons: ItemIcons = ItemIcons.new()
var _hotbar: HBoxContainer = HBoxContainer.new()
var _screen: DropArea = DropArea.new()
var _hold_side: PanelContainer
var _hold_grid: GridContainer = GridContainer.new()
var _load: Label = Label.new()
## What can be done with what is in hand.
var _hint: Label = Label.new()
## Every slot on screen.
var _views: Array[SlotView] = []


## Covers everything behind the panels. What is dragged onto it is dropped on the ground.
class DropArea:
	extends ColorRect
	signal received(from: SlotView)

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is SlotView

	func _drop_data(_at: Vector2, data: Variant) -> void:
		received.emit(data as SlotView)


func _ready() -> void:
	layer = 2
	add_child(_icons)
	for slot: int in int(Tuning.number("inventory.hotbar_slots")):
		_hotbar.add_child(_new_slot(ItemWorld.BACKPACK, slot))
	_hotbar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 14)
	_hotbar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hotbar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_screen.color = Color(0, 0, 0, 0.35)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.received.connect(func(from: SlotView) -> void: game.items.drop(from.where, from.index, from.stack.count))
	add_child(_screen)
	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 14)
	_screen.add_child(column)
	_hold_side = _new_panel(column, "Ship's hold", Label.new(), _hold_grid)
	var pack_grid: GridContainer = GridContainer.new()
	_new_panel(column, "Backpack", _load, pack_grid)
	_fill(pack_grid, ItemWorld.BACKPACK, int(Tuning.number("inventory.backpack_slots")))
	var help: Label = Label.new()
	help.text = "Drag to move, or off the panel to drop.   Shift+click: send across.   Right-click: split.   R: sort."
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_constant_override("outline_size", 6)
	help.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	column.add_child(help)
	# In front of the screen, so things can be dragged onto it.
	add_child(_hotbar)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 124)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	add_child(_hint)
	game.items.changed.connect(_refresh)
	game.items.hold_opened.connect(open)
	game.net.left.connect(func(_reason: String) -> void: _set_open(false))
	game.started.connect(_refresh)
	game.started.connect(func() -> void: game.hands.choose(chosen))
	_set_open(false)
	_choose(0)


## Shows the backpack, and a ship's hold if one is given.
func open(hold: int = NONE) -> void:
	if game.player == null:
		return
	open_hold = hold
	# Ships differ in how much they hold.
	if hold != NONE and _hold_grid.get_child_count() != game.items.hold(hold).slots.size():
		_fill(_hold_grid, hold, game.items.hold(hold).slots.size())
	for view: SlotView in _hold_grid.get_children():
		view.where = hold
	_set_open(true)
	MouseGrab.release()


func close() -> void:
	if is_open:
		_set_open(false)
		MouseGrab.hold()


func _process(_delta: float) -> void:
	_hotbar.visible = game.player != null
	if is_open and open_hold != NONE and not game.items.at_hatch(open_hold):
		close()


func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo or game.player == null:
		return
	# With the mouse free and no backpack open, a menu is up, and the keys belong to it.
	if not is_open and not MouseGrab.is_held():
		return
	if press(key.physical_keycode, key.shift_pressed):
		get_viewport().set_input_as_handled()


## Returns whether the key meant something here.
func press(key: Key, shift: bool = false) -> bool:
	if key >= KEY_1 and key < KEY_1 + _hotbar.get_child_count():
		_choose(key - KEY_1)
		return true
	match key:
		KEY_TAB, KEY_I:
			if is_open:
				close()
			else:
				open()
			return true
		KEY_G:
			var held: ItemStack = _held(ItemWorld.BACKPACK, chosen)
			if held != null and not is_open:
				game.items.drop(ItemWorld.BACKPACK, chosen, held.count if shift else 1)
			return true
		KEY_F:
			game.items.use(chosen)
			return true
		KEY_E, KEY_ESCAPE:
			if is_open:
				close()
				return true
		KEY_R:
			if is_open:
				game.items.sort(ItemWorld.BACKPACK if open_hold == NONE else open_hold)
				return true
	return false


func _choose(slot: int) -> void:
	chosen = slot
	for i: int in _hotbar.get_child_count():
		(_hotbar.get_child(i) as SlotView).choose(i == slot)
	game.hands.choose(slot)
	_show_hint()


func _set_open(now: bool) -> void:
	is_open = now
	if not now:
		open_hold = NONE
	_screen.visible = now
	_hold_side.visible = open_hold != NONE
	_refresh()
	toggled.emit(now)


func _refresh() -> void:
	for view: SlotView in _views:
		view.display(_held(view.where, view.index), _icons)
	_show_hint()
	var pack: Storage = game.items.pack()
	if pack != null:
		var most: float = Tuning.number("inventory.comfortable_weight")
		_load.text = "%s / %d%s" % [String.num(pack.weight(), 1), int(most), "   Too heavy: you're slower" if pack.weight() > most else ""]
		_load.modulate = Color(1.0, 0.55, 0.4) if pack.weight() > most else Color.WHITE


func _show_hint() -> void:
	_hint.text = ""
	if game.player != null and not is_open and game.items.can_use(chosen):
		var kind: ItemKind = ItemCatalog.kind(_held(ItemWorld.BACKPACK, chosen).kind)
		_hint.text = "F: %s %s" % [kind.verb(), kind.title]
	var held: ItemStack = _held(ItemWorld.BACKPACK, chosen)
	if held != null and not is_open and game.guns.gun(held.kind) != null:
		_hint.text = "Click: fire %s" % ItemCatalog.kind(held.kind).title
	if held != null and not is_open and game.player != null and game.net.features.on(&"throwing") and not game.digging.digs(held.kind):
		_hint.text += ("   " if _hint.text != "" else "") + "Right-click: throw"


func _held(where: int, slot: int) -> ItemStack:
	var storage: Storage = game.items.place(where)
	return storage.at(slot) if storage != null else null


# --- What the mouse asks for ---

func _on_received(from: SlotView, to: SlotView) -> void:
	if from.stack != null:
		game.items.move(from.where, from.index, to.where, to.index, from.stack.count)


func _on_sent(view: SlotView) -> void:
	if open_hold != NONE:
		game.items.send(view.where, view.index, open_hold if view.where == ItemWorld.BACKPACK else ItemWorld.BACKPACK)


func _on_split(view: SlotView) -> void:
	var free: int = game.items.place(view.where).slots.find(null)
	if view.stack.count > 1 and free >= 0:
		game.items.move(view.where, view.index, view.where, free, floori(view.stack.count / 2.0))


# --- Building it ---

func _new_slot(where: int, index: int) -> SlotView:
	var view: SlotView = SlotView.new(where, index)
	view.received.connect(_on_received)
	view.sent.connect(_on_sent)
	view.split.connect(_on_split)
	_views.append(view)
	return view


func _fill(grid: GridContainer, where: int, slots: int) -> void:
	for view: SlotView in grid.get_children():
		_views.erase(view)
		grid.remove_child(view)
		view.queue_free()
	for slot: int in slots:
		grid.add_child(_new_slot(where, slot))


func _new_panel(parent: Control, title: String, note: Label, grid: GridContainer) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0.24, 0.17, 0.11, 0.95)
	box.border_color = Color(0.5, 0.37, 0.22)
	box.set_border_width_all(3)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", box)
	var column: VBoxContainer = VBoxContainer.new()
	var top: HBoxContainer = HBoxContainer.new()
	var words: Label = Label.new()
	words.text = title
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(words)
	top.add_child(note)
	column.add_child(top)
	grid.columns = COLUMNS
	column.add_child(grid)
	panel.add_child(column)
	parent.add_child(panel)
	return panel
