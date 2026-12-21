class_name ConditionKind
extends RefCounted
## Something that can be the matter with a thing for a while, because of what is on it or in it. Described in data/conditions.json.

## Permanent: messages and saves refer to it.
var id: StringName
var title: String
var about: String
## The highest level.
var most: int
## The effect that shows it, in data/effects.json.
var look: StringName
## The substance that one level puts into everything nearby, or empty. Which place, liters a second, and how far.
var gives_off: StringName = &""
var gives_off_to: StringName
var gives_off_liters: float
var reach: float
## What one level does to each stat.
var stats: Dictionary[StringName, float] = {}
