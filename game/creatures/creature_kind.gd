class_name CreatureKind
extends RefCounted
## What is true of every creature of one kind. Described in data/creatures.json.

## Permanent: sea_biomes.json refers to it, and so do messages.
var id: StringName
## In assets/models.
var model: StringName
## Meters across. It hits whoever comes within half of this of its middle.
var size: float
## Meters of it under water when it rests.
var draft: float
## How near a player must be for it to leap.
var notice: float
## Seconds it squats first, which warns people and gives the news time to reach every PC.
var wind_up: float
## The top of a leap above the water, the farthest one goes, and how many seconds it takes.
var leap_height: float
var leap_length: float
var leap_time: float
## Seconds from landing until it may squat again.
var rest: float
## How fast it throws whoever it hits.
var shove: float
## Liters of each substance it leaves on them.
var leaves: Dictionary[StringName, float] = {}
## In effects.json, for when it leaves the water and comes back.
var splash: StringName
