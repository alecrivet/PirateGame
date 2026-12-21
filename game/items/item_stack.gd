class_name ItemStack
extends RefCounted
## Some items of one kind, in one slot.

var kind: StringName
var count: int
## Whatever sets these apart from others of their kind, such as a gear level. Usually empty.
var extras: Dictionary


func _init(what: StringName, how_many: int, special: Dictionary = {}) -> void:
	kind = what
	count = how_many
	extras = special


## Whether the two could share a slot.
func matches(other: ItemStack) -> bool:
	return kind == other.kind and extras == other.extras


func part(how_many: int) -> ItemStack:
	return ItemStack.new(kind, how_many, extras.duplicate(true))


func weight() -> float:
	return ItemCatalog.kind(kind).weight * count


## Such as "3 Stone", or just "Club".
func words() -> String:
	var title: String = ItemCatalog.kind(kind).title
	return title if count == 1 else "%d %s" % [count, title]


## For messages and saves: [kind, count] and then extras, if any.
func to_data() -> Array:
	var data: Array = [String(kind), count]
	if not extras.is_empty():
		data.append(extras)
	return data


## Null if this isn't an item the game knows.
static func from_data(data: Array) -> ItemStack:
	if data.size() < 2 or not (data[0] is String or data[0] is StringName) or not (data[1] is int or data[1] is float):
		return null
	if ItemCatalog.kind(data[0]) == null or int(data[1]) < 1:
		return null
	var special: Dictionary = {}
	if data.size() > 2 and data[2] is Dictionary:
		special = data[2].duplicate(true)
		for key: Variant in special:
			# JSON has no whole numbers, and 3.0 would not match 3.
			if special[key] is float and special[key] == floorf(special[key]):
				special[key] = int(special[key])
	return ItemStack.new(data[0], int(data[1]), special)
