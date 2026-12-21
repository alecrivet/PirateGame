class_name DigRules
extends RefCounted
## What a shovel may do to the land. Land is never free: digging a block gives an item, and piling
## one up uses that same item, so no amount of digging and filling turns one material into another.
## For that, a column's own ground can only be filled in with what it was made of, and a pile on top
## of it is all of one material.

enum Action {DIG, RAISE, LEVEL}

## Aiming at the sky, or past what a shovel reaches.
const NOWHERE: Vector2i = Vector2i(1 << 30, 1 << 30)


## One block to take away or add, or why not.
class Plan:
	var column: Vector2i
	## The top of the column now and afterward.
	var before: int
	var after: int
	## What the column's top is made of afterward. One of IslandGenerator.Surface.
	var surface: int
	## What the block that comes or goes is made of.
	var material: int
	## The item this gives when digging, or uses when piling up.
	var item: StringName = &""
	## Empty if nothing is in the way.
	var refusal: String = ""

	func adds() -> bool:
		return after > before

	## The lowest corner of the block that comes or goes.
	func block() -> Vector3i:
		return Vector3i(column.x, maxi(before, after) - 1, column.y)


var _terrain: TerrainData
var _to_dock: Transform3D
var _limit: int = int(Tuning.number("world.max_height_change"))
var _reach: float:
	get: return Tuning.number("dig.reach")
## The item each surface is made of.
var _items: Dictionary[int, ItemKind] = {}


func _init(terrain: TerrainData, dock: Transform3D) -> void:
	_terrain = terrain
	_to_dock = dock.affine_inverse()
	for kind: ItemKind in ItemCatalog.kinds().values():
		for surface: int in kind.grounds:
			_items[surface] = kind


## Returns what is wrong with the items land is made of, or "". Every surface must be exactly one item.
static func problem_with(kinds: Array[ItemKind]) -> String:
	var found: Dictionary[int, StringName] = {}
	for kind: ItemKind in kinds:
		if kind.dig_seconds > 0.0 and GunCatalog.kind(kind.id) != null:
			return "\"%s\" both digs and shoots, with the same button" % kind.id
		for surface: int in kind.grounds:
			if found.has(surface):
				return "\"%s\" and \"%s\" are both the ground \"%s\"" % [found[surface], kind.id, _name(surface)]
			found[surface] = kind.id
	for surface: int in IslandGenerator.Surface.values():
		if not found.has(surface):
			return "no item is the ground \"%s\", so digging it would give nothing" % _name(surface)
	return ""


static func _name(surface: int) -> String:
	return String(IslandGenerator.Surface.find_key(surface)).to_lower()


## The column someone looks at from their eye. Looking down past what they reach picks the last one they
## do reach, so there is always something to dig ahead.
func aim(eye: Vector3, way: Vector3) -> Vector2i:
	var from: Vector2 = Vector2(eye.x, eye.z)
	var flat: Vector2 = Vector2(way.x, way.z)
	var column: Vector2i = Vector2i(from.floor())
	var last: Vector2i = column
	var enter: float = 0.0
	while _distance(column, eye) <= _reach:
		# How far along the look it crosses into the next column, and over which side.
		var leave: float = INF
		var side: Vector2i = Vector2i.ZERO
		for axis: int in 2:
			if is_zero_approx(flat[axis]):
				continue
			var ahead: int = 1 if flat[axis] > 0.0 else 0
			var crossing: float = (column[axis] + ahead - from[axis]) / flat[axis]
			if crossing < leave:
				leave = crossing
				side = Vector2i.ZERO
				side[axis] = 1 if flat[axis] > 0.0 else -1
		if side == Vector2i.ZERO:
			return column if way.y < 0.0 else NOWHERE
		if eye.y + way.y * (leave if way.y < 0.0 else enter) <= _terrain.height(column.x, column.y):
			return column
		last = column
		enter = leave
		column += side
	return last if way.y < 0.0 else NOWHERE


## Whether leveling this column to someone's feet means DIG or RAISE, or LEVEL if it's already done.
func toward(column: Vector2i, feet: float) -> Action:
	var gap: int = roundi(feet) - _terrain.height(column.x, column.y)
	return Action.LEVEL if gap == 0 else (Action.RAISE if gap > 0 else Action.DIG)


## What digging or raising a column would do. The leeway is for the host, who is a little behind on where people are.
func plan(action: Action, column: Vector2i, feet: Vector3, pack: Storage, leeway: float = 0.0) -> Plan:
	var made: Plan = Plan.new()
	made.column = column
	made.before = _terrain.height(column.x, column.y)
	made.after = made.before + (1 if action == Action.RAISE else -1)
	var natural: int = _terrain.generator.height(column.x, column.y)
	var original: int = _terrain.generator.surface(column.x, column.y)
	var piled: int = _terrain.surface(column.x, column.y)
	made.surface = piled if made.after > natural else original
	# Height doesn't count: whoever holds a shovel can always dig their way out of a hole.
	if _distance(column, feet) > _reach + leeway:
		made.refusal = "Too far away"
	elif _is_harbor(column):
		made.refusal = "The dock needs this ground"
	elif absi(made.after - natural) > _limit:
		made.refusal = "It won't pile any higher" if made.adds() else "Too hard to dig any deeper"
	if made.adds():
		_choose_material(made, natural, pack)
		made.material = made.surface
	else:
		made.material = piled if made.before > natural else original
		made.item = _items[made.material].id
	return made


func _choose_material(made: Plan, natural: int, pack: Storage) -> void:
	var missing: String
	if made.before == natural:
		# A new pile can be of anything: whatever comes first in the backpack.
		missing = "Nothing to pile up. Dig some first"
		for stack: ItemStack in pack.slots:
			if stack != null and ItemCatalog.kind(stack.kind).is_ground():
				made.item = stack.kind
				made.surface = ItemCatalog.kind(stack.kind).grounds[0]
				return
	else:
		var needed: ItemKind = _items[made.surface]
		made.item = needed.id
		missing = ("Only more %s sticks to this" if made.before > natural else "You need %s to fill this in") % needed.title.to_lower()
		if pack.total(needed.id) > 0:
			return
	if made.refusal == "":
		made.refusal = missing


## Whether someone standing here would end up inside a new block.
static func would_bury(feet: Vector3, block: Vector3i) -> bool:
	if feet.y >= block.y + 1 or feet.y + PlayerMotor.HEIGHT <= block.y:
		return false
	var closest: Vector2 = Vector2(clampf(feet.x, block.x, block.x + 1), clampf(feet.z, block.z, block.z + 1))
	return closest.distance_to(Vector2(feet.x, feet.z)) < PlayerMotor.RADIUS


## Ground made level for the dock and its ships. Digging there would leave no way ashore.
func _is_harbor(column: Vector2i) -> bool:
	var spot: Vector3 = _to_dock * Vector3(column.x + 0.5, 0.0, column.y + 0.5)
	return (absf(spot.x) <= IslandGenerator.HARBOR_SIDE and spot.z <= IslandGenerator.HARBOR_INLAND
			and spot.z >= -IslandGenerator.HARBOR_OUT)


func _distance(column: Vector2i, from: Vector3) -> float:
	return (Vector2(column) + Vector2(0.5, 0.5)).distance_to(Vector2(from.x, from.z))
