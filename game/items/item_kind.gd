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
## Levels of conditions that using one adds or takes away. Empty if it can't be used.
var use: Dictionary[StringName, int] = {}
## Handed out until there is another way to get them.
var start_in_hold: int = 0
var start_in_pack: int = 0


## What using one is called, such as "Drink", or "" if it can't be used.
func verb() -> String:
	return ItemCatalog.VERBS[String(category)] if not use.is_empty() else ""
