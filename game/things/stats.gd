class_name Stats
extends RefCounted
## The numbers that conditions, and later gear and food, can change. Each one is used somewhere in
## the game: add one here only together with the code that reads it.

## Shares of the usual value. Several changes multiply, so their order never matters.
## Digest is how fast a body uses up what is inside it, and mend how fast it heals. Tender is how much
## of a hurt gets through. Hands is whether they can use things: none at 0.
const SHARES: Array[StringName] = [&"walk", &"swim", &"jump", &"digest", &"mend", &"tender", &"hands"]
## Amounts that add up from zero. Stagger is how many degrees off course someone walks and steers.
## Slur counts how many words come out wrong in one line of speech.
## Harm is how many blocks of health are gone, tilt how many degrees someone lies forward, and anyone
## helpless needs a friend, or wakes at the dock.
const AMOUNTS: Array[StringName] = [&"stagger", &"harm", &"tilt", &"helpless", &"slur"]


static func has(stat: StringName) -> bool:
	return stat in SHARES or stat in AMOUNTS


## The value when nothing changes it.
static func usual(stat: StringName) -> float:
	return 1.0 if stat in SHARES else 0.0


## Adds one more change, as many times over as its level.
static func combine(stat: StringName, so_far: float, change: float, level: int) -> float:
	return so_far * pow(change, level) if stat in SHARES else so_far + change * level
