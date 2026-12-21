class_name Storage
extends RefCounted
## A row of slots that hold items: a backpack, a ship's hold, later a chest.
## No rule here ever creates or destroys an item. What doesn't fit stays where it was.

## Each is a stack, or null when empty. Read these freely, but change them only through the functions.
var slots: Array[ItemStack] = []


func _init(size: int) -> void:
	slots.resize(size)


## The stack in a slot, or null if it's empty or there is no such slot.
func at(slot: int) -> ItemStack:
	return slots[slot] if slot >= 0 and slot < slots.size() else null


## Tops up matching stacks, then uses empty slots. Returns how many didn't fit.
func add(stack: ItemStack) -> int:
	var left: int = stack.count
	var most: int = ItemCatalog.kind(stack.kind).stack
	for held: ItemStack in slots:
		if held != null and held.matches(stack):
			var moved: int = mini(left, most - held.count)
			held.count += moved
			left -= moved
	for slot: int in slots.size():
		if left > 0 and slots[slot] == null:
			slots[slot] = stack.part(mini(left, most))
			left -= slots[slot].count
	return left


## Whether at least one of these would fit.
func has_room(stack: ItemStack) -> bool:
	return slots.any(func(held: ItemStack) -> bool:
		return held == null or (held.matches(stack) and held.count < ItemCatalog.kind(held.kind).stack))


## Removes up to this many from a slot and returns them, or null if there was nothing to take.
func take(slot: int, count: int) -> ItemStack:
	var held: ItemStack = at(slot)
	if held == null or count < 1:
		return null
	var taken: ItemStack = held.part(mini(count, held.count))
	held.count -= taken.count
	if held.count == 0:
		slots[slot] = null
	return taken


func total(kind: StringName) -> int:
	var sum: int = 0
	for held: ItemStack in slots:
		if held != null and held.kind == kind:
			sum += held.count
	return sum


func weight() -> float:
	var sum: float = 0.0
	for held: ItemStack in slots:
		if held != null:
			sum += held.weight()
	return sum


## Joins matching stacks and puts them in the order of the data file, at the front.
func sort() -> void:
	var order: Array[StringName] = ItemCatalog.kinds().keys()
	var held: Array[ItemStack] = slots.filter(func(stack: ItemStack) -> bool: return stack != null)
	held.sort_custom(func(a: ItemStack, b: ItemStack) -> bool:
		if a.kind != b.kind:
			return order.find(a.kind) < order.find(b.kind)
		return JSON.stringify(a.extras) < JSON.stringify(b.extras))
	slots.fill(null)
	for stack: ItemStack in held:
		add(stack)


## Moves some of a stack to a slot. Matching stacks merge as far as they fit. A different stack
## changes places, if all of this one is moving. Returns false if nothing happened.
static func move(from: Storage, slot: int, to: Storage, to_slot: int, count: int) -> bool:
	var moving: ItemStack = from.at(slot)
	if moving == null or count < 1 or to_slot < 0 or to_slot >= to.slots.size() or (from == to and slot == to_slot):
		return false
	var other: ItemStack = to.slots[to_slot]
	if other == null:
		to.slots[to_slot] = from.take(slot, count)
		return true
	if other.matches(moving):
		var taken: ItemStack = from.take(slot, mini(count, ItemCatalog.kind(other.kind).stack - other.count))
		if taken == null:
			return false
		other.count += taken.count
		return true
	if count < moving.count:
		return false
	from.slots[slot] = other
	to.slots[to_slot] = moving
	return true


## Moves as much of a stack as fits to wherever there is room. Returns false if nothing fits.
static func send(from: Storage, slot: int, to: Storage) -> bool:
	var moving: ItemStack = from.at(slot)
	if moving == null or from == to or not to.has_room(moving):
		return false
	from.slots[slot] = null
	var left: int = to.add(moving)
	if left > 0:
		from.slots[slot] = moving.part(left)
	return true


## For messages and saves: [slot, kind, count, extras if any] for each stack.
func to_data() -> Array:
	var data: Array = []
	for slot: int in slots.size():
		if slots[slot] != null:
			data.append([slot] + slots[slot].to_data())
	return data


## Replaces everything. Skips what the game doesn't know, such as an item from a newer version.
func load_data(data: Array) -> void:
	slots.fill(null)
	var spare: Array[ItemStack] = []
	for entry: Variant in data:
		if not entry is Array or entry.size() < 3 or not (entry[0] is int or entry[0] is float):
			continue
		var stack: ItemStack = ItemStack.from_data(entry.slice(1))
		var slot: int = int(entry[0])
		if stack == null or slot < 0 or slot >= slots.size():
			push_warning("Left out something the game doesn't know: %s" % [entry])
			continue
		var most: int = ItemCatalog.kind(stack.kind).stack
		if stack.count > most:
			# Stacks may have become smaller since this was saved.
			spare.append(stack.part(stack.count - most))
			stack.count = most
		slots[slot] = stack
	for stack: ItemStack in spare:
		add(stack)
