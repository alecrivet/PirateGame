class_name SeaRule
extends RefCounted
## Where one kind of thing turns up in a sea biome. The world is divided into squares, with at most one in each.

## The biome it belongs to.
var biome: StringName
## What it is: a name that whoever makes these things knows.
var kind: StringName
## What people call one.
var title: String
## Width of a square in meters. Two of a kind are never closer than half of this.
var spacing: float
## How likely a square in the thick of the biome is to have one, from 0 to 1.
var chance: float
## The water must be this deep, for this many meters around.
var depth: float
var room: float
