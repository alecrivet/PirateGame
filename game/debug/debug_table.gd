class_name DebugTable
extends Node3D
## For trying things out: a raft beside the dock, with a table holding one of every kind of item.
## It fills itself from the item catalog and grows with it. It comes and goes with the "debug_table"
## switch, which --debug turns on. The items are ordinary dropped ones, so everyone sees and takes them as usual.

const PLANK: float = 1.0
const PLANK_COLORS: Array[Color] = [Color(0.45, 0.31, 0.18), Color(0.4, 0.27, 0.15)]
const TABLE_COLOR: Color = Color(0.62, 0.45, 0.27)

var game: Game

## The dropped item lying in each kind's place. Only on the host.
var _lying: Dictionary[StringName, int] = {}
var _empty_for: Dictionary[StringName, float] = {}
var _in_game: bool = false
var _is_out: bool = false


func _init(owner_game: Game) -> void:
	name = "DebugTable"
	game = owner_game
	game.net.joined.connect(func() -> void: _in_game = true)
	game.net.left.connect(func(_reason: String) -> void:
		_in_game = false
		_clear())


## The raft seen from above, in the dock's own space, for this many items.
static func raft(count: int) -> Rect2:
	var aisle: float = Tuning.number("debug.aisle")
	var along: float = Tuning.number("debug.items_per_table") * Tuning.number("debug.item_spacing") + PLANK * 2.0
	return Rect2(Ground.DOCK_WIDTH / 2.0, -Tuning.number("debug.raft_start") - along,
			aisle + tables(count) * (Tuning.number("debug.table_depth") + aisle), along)


static func tables(count: int) -> int:
	return ceili(count / Tuning.number("debug.items_per_table"))


## Middle of a table's top, in the dock's own space.
static func table_top(table: int) -> Vector3:
	var depth: float = Tuning.number("debug.table_depth")
	var aisle: float = Tuning.number("debug.aisle")
	return Vector3(Ground.DOCK_WIDTH / 2.0 + aisle + depth / 2.0 + table * (depth + aisle),
			Tuning.number("debug.table_height"), raft(1).get_center().y)


## Where the item with this number lies, in the dock's own space.
static func place(index: int) -> Vector3:
	var row: int = int(Tuning.number("debug.items_per_table"))
	var along: float = (index % row - (row - 1) / 2.0) * Tuning.number("debug.item_spacing")
	return table_top(index / row) - Vector3(0.0, 0.0, along)


func _physics_process(delta: float) -> void:
	if _in_game and game.net.features.on(&"debug_table") != _is_out:
		if _is_out:
			_clear()
		else:
			_set_out()
	for kind: StringName in _lying:
		if game.items.drops.has(_lying[kind]):
			continue
		_empty_for[kind] = _empty_for.get(kind, 0.0) + delta
		if _empty_for[kind] >= Tuning.number("debug.refill_seconds"):
			_lay(kind)


func _set_out() -> void:
	_is_out = true
	transform = game.ground.dock_transform()
	var kinds: Array[StringName] = ItemCatalog.kinds().keys()
	_build(kinds.size())
	if game.net.is_host():
		for kind: StringName in kinds:
			_lay(kind)


func _clear() -> void:
	_is_out = false
	if _in_game:
		for drop_id: int in _lying.values():
			game.items.take_away(drop_id)
	_lying.clear()
	_empty_for.clear()
	game.ground.obstacles.clear()
	for part: Node in get_children():
		part.queue_free()


func _lay(kind: StringName) -> void:
	var spot: Vector3 = transform * place(ItemCatalog.kinds().keys().find(kind))
	_lying[kind] = game.items.lay(ItemStack.new(kind, 1), spot)
	_empty_for.erase(kind)


func _build(count: int) -> void:
	var floor_area: Rect2 = raft(count)
	game.ground.obstacles.append(floor_area)
	var body: StaticBody3D = StaticBody3D.new()
	add_child(body)
	var thickness: float = Tuning.number("debug.raft_thickness")
	var middle: Vector2 = floor_area.get_center()
	_make_solid(body, Vector3(floor_area.size.x, thickness, floor_area.size.y), Vector3(middle.x, -thickness / 2.0, middle.y))
	for plank: int in roundi(floor_area.size.y / PLANK):
		_show(body, Vector3(floor_area.size.x, thickness, PLANK),
				Vector3(middle.x, -thickness / 2.0, floor_area.position.y + (plank + 0.5) * PLANK), PLANK_COLORS[plank % 2])
	var height: float = Tuning.number("debug.table_height")
	var length: float = floor_area.size.y - PLANK * 2.0
	var depth: float = Tuning.number("debug.table_depth")
	for table: int in tables(count):
		var top: Vector3 = table_top(table)
		_make_solid(body, Vector3(depth, height, length), top - Vector3(0.0, height / 2.0, 0.0))
		_show(body, Vector3(depth, 0.1, length), top - Vector3(0.0, 0.05, 0.0), TABLE_COLOR)
		for end: float in [-1.0, 0.0, 1.0]:
			_show(body, Vector3(depth * 0.7, height - 0.1, 0.2),
					Vector3(top.x, (height - 0.1) / 2.0, top.z + end * (length / 2.0 - 0.3)), PLANK_COLORS[1])


func _make_solid(body: StaticBody3D, size: Vector3, center: Vector3) -> void:
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = box
	shape.position = center
	body.add_child(shape)


func _show(body: StaticBody3D, size: Vector3, center: Vector3, color: Color) -> void:
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 1.0
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh.material = paint
	var shown: MeshInstance3D = MeshInstance3D.new()
	shown.mesh = mesh
	shown.position = center
	body.add_child(shown)
