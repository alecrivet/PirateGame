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
## Handed out until there is another way to get them.
var start_in_hold: int = 0
var start_in_pack: int = 0
