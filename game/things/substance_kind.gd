class_name SubstanceKind
extends RefCounted
## Something that can be on or in things, measured in liters. Feelings count too: cheer fills a heart.
## Described in data/substances.json. Rules read these numbers and never ask which substance it is.

## Permanent: saves refer to it.
var id: StringName
## Where it comes from by itself, one of SubstanceCatalog.SOURCES, and the place it goes to.
var sources: Dictionary[StringName, StringName] = {}
## For each place it can be, how many seconds a thing that's full of it takes to lose it all.
var lasts: Dictionary[StringName, float] = {}
## For each place, the levels of conditions it gives a thing that's full of it.
var gives: Dictionary[StringName, Dictionary] = {}
