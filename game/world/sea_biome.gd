class_name SeaBiome
extends RefCounted
## What is true of one kind of sea. Described in data/sea_biomes.json.

## Permanent: saved games refer to it.
var id: StringName
var title: String
## Usual distance in meters from the middle of one patch to the next.
var patch_size: float
## How much of the open sea it covers, from 0 to 1.
var share: float
## There is none within this many meters of the dock.
var clear_of_dock: float
## How fast ships and swimmers go in the thick of it, as a share of their usual speed.
var ship_pace: float
var swim_pace: float
## The water, from the bottom of a wave to the top.
var colors: Array[Color] = []
## What stands in it, and what lives in it.
var props: Array[SeaRule] = []
var creatures: Array[SeaRule] = []
