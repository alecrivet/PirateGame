class_name ItemKind
extends RefCounted
## What is true of every item of one kind. Described in data/items.json.

## Permanent: saved games refer to it.
var id: StringName
var title: String
var category: StringName
## Of a single one.
var weight: float
## How many fit in one slot.
var stack: int
## In assets/models.
var model: StringName
var about: String
## Liters of substances in one, which eating or drinking it puts inside you.
var holds: Dictionary[StringName, float] = {}
## Seconds between two blocks when digging with it, or 0 if it can't dig.
var dig_seconds: float = 0.0
## Each IslandGenerator.Surface that is made of it. A pile of it becomes the first.
var grounds: Array[int] = []
## The dust and the sound of digging it.
var ground_look: StringName
var ground_sound: StringName
## The burst it makes when smashed, spilling what it holds, or empty if it can't be.
var breaks: StringName = &""
## Handed out until there is another way to get them.
var start_in_hold: int = 0
var start_in_pack: int = 0


func is_ground() -> bool:
	return not grounds.is_empty()


## What using one is called, such as "Drink", or "" if it can't be used.
func verb() -> String:
	return ItemCatalog.VERBS[String(category)] if not holds.is_empty() else ""
