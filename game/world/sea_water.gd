class_name SeaWater
extends RefCounted
## What water is like. The plain sea's is described in data/plain_sea.json, and each SeaBiome has its own.

## From the bottom of a wave to the top.
var colors: Array[Color] = []
## How far you can see under water, in meters.
var sight: float
## How far down daylight gets, in meters: two thirds of it is gone by there.
var light_depth: float
## What floats in it: loops from data/effects.json.
var drift: Array[StringName] = []
