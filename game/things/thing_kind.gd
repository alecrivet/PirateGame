class_name ThingKind
extends RefCounted
## A kind of thing that substances and feelings can get to. Described in data/things.json.

## Permanent: saves refer to it.
var id: StringName
## How many liters fit in each of its places. It lacks the places that aren't here.
var room: Dictionary[StringName, float] = {}
