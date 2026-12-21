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
## Seconds between two blocks when digging with it, or 0 if it can't dig.
var dig_seconds: float = 0.0
## Which IslandGenerator.Surface is made of it, or -1. With it, the dust and the sound of digging it.
var ground: int = -1
var ground_look: StringName
var ground_sound: StringName
## Handed out until there is another way to get them.
var start_in_hold: int = 0
var start_in_pack: int = 0


func is_ground() -> bool:
	return ground >= 0


## What using one is called, such as "Drink", or "" if it can't be used.
func verb() -> String:
	return ItemCatalog.VERBS[String(category)] if not use.is_empty() else ""
