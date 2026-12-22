class_name ConditionKind
extends RefCounted
## Something that can be the matter with a thing for a while, because of what is on it or in it. Described in data/conditions.json.

## One substance a condition puts into everything nearby.
class GivesOff:
	extends RefCounted
	var substance: StringName
	## The place it goes to.
	var to: StringName
	## A second, for each level.
	var liters: float
	var reach: float

## Permanent: messages and saves refer to it.
var id: StringName
var title: String
var about: String
## The highest level.
var most: int
## What fills the thing must give more than this before it happens at all.
var from: float = 0.0
## The effect that shows it, in data/effects.json.
var look: StringName
var gives_off: Array[GivesOff] = []
## What one level does to each stat.
var stats: Dictionary[StringName, float] = {}
