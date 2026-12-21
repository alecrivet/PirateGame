class_name ConditionKind
extends RefCounted
## Something that can be the matter with a thing for a while. Described in data/conditions.json.

## Permanent: messages and saves refer to it.
var id: StringName
var title: String
var about: String
## How long one level lasts.
var seconds: float
## The highest level.
var most: int
## The effect that shows it, in data/effects.json.
var look: StringName
## What causes it without anyone using anything, one of ConditionCatalog.SOURCES, or empty.
var source: StringName = &""
## What one level does to each stat.
var stats: Dictionary[StringName, float] = {}
## Levels taken off other conditions when this one starts.
var lowers: Dictionary[StringName, int] = {}
