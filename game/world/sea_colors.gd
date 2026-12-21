class_name SeaColors
extends RefCounted
## The colors of the water at any place: plain sea, turning into the colors of its biomes by SeaBiomes.amount().
## Like SeaBiomes, any thread may ask it anything at any time.

## Water with no biome in it, from the bottom of a wave to the top.
const PLAIN: Array[Color] = [
	Color(0.05, 0.24, 0.40), Color(0.07, 0.31, 0.48), Color(0.09, 0.38, 0.55), Color(0.14, 0.46, 0.62), Color(0.24, 0.57, 0.69),
]

var _sea: SeaBiomes
var _biomes: Array[SeaBiome]


func _init(sea: SeaBiomes) -> void:
	_sea = sea
	_biomes = sea.biomes()


## From the bottom of a wave to the top. Where biomes overlap, each counts for as much as there is of it.
func at(place: Vector2) -> Array[Color]:
	var mixed: Array[Color] = PLAIN
	var total: float = 0.0
	var plain: float = 1.0
	for biome: SeaBiome in _biomes:
		var amount: float = _sea.amount(biome.id, place)
		if amount == 0.0:
			continue
		total += amount
		plain *= 1.0 - amount
		mixed = _mix(mixed, biome.colors, amount / total)
	return _mix(mixed, PLAIN, plain)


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
