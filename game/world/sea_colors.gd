class_name SeaColors
extends RefCounted
## The colors of the water at any place: plain sea, turning into the colors of its biomes by SeaBiomes.amount().
## Like SeaBiomes, any thread may ask it anything at any time.
## What the water is like below the surface travels in the colors' alpha, because it mixes the same way and
## under_water.gdshader needs it in the same places. Alpha holds the square root of the share of light lost in each
## meter: across in the lowest color, and down in the one above it. The root keeps clear water apart in a texture's few steps.

const ACROSS: int = 0
const DOWN: int = 1

var _sea: SeaBiomes
var _biomes: Array[SeaBiome]
var _plain: Array[Color]
## For each biome, its colors with their alpha filled in.
var _own: Array[Array] = []


func _init(sea: SeaBiomes) -> void:
	_sea = sea
	_biomes = sea.biomes()
	_plain = _packed(SeaBiomeCatalog.plain())
	for biome: SeaBiome in _biomes:
		_own.append(_packed(biome))


## How far you can see under water where it has these colors, in meters.
static func sight(colors: Array[Color]) -> float:
	return 1.0 / pow(colors[ACROSS].a, 2.0)


## How far down daylight gets there, in meters.
static func light_depth(colors: Array[Color]) -> float:
	return 1.0 / pow(colors[DOWN].a, 2.0)


## From the bottom of a wave to the top. Where biomes overlap, each counts for as much as there is of it.
func at(place: Vector2) -> Array[Color]:
	var mixed: Array[Color] = _plain
	var total: float = 0.0
	var plain: float = 1.0
	for i: int in _biomes.size():
		var amount: float = _sea.amount(_biomes[i].id, place)
		if amount == 0.0:
			continue
		total += amount
		plain *= 1.0 - amount
		mixed = _mix(mixed, _own[i], amount / total)
	return _mix(mixed, _plain, plain)


func _packed(water: SeaWater) -> Array[Color]:
	var colors: Array[Color] = water.colors.duplicate()
	colors[ACROSS].a = sqrt(1.0 / water.sight)
	colors[DOWN].a = sqrt(1.0 / water.light_depth)
	return colors


func _mix(from: Array[Color], to: Array[Color], share: float) -> Array[Color]:
	# Most places are all one thing or the other, and this is far quicker.
	if share == 0.0:
		return from
	if share == 1.0:
		return to
	var mixed: Array[Color] = []
	for i: int in from.size():
		mixed.append(from[i].lerp(to[i], share))
	return mixed
