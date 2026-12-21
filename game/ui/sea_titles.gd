class_name SeaTitles
extends RefCounted
## Decides when to show the names of the biomes a player sails into: for a few seconds, once each time they enter.
## They have to get well out of one before they can enter it again, so rocking over its border shows nothing new.

var _sea: SeaBiomes
## The biomes they're in, and how many seconds each name still shows.
var _inside: Dictionary[StringName, float] = {}


func _init(sea: SeaBiomes) -> void:
	_sea = sea


## Call every frame with where the player is. Returns the names to show, one to a line, or "".
func step(at: Vector2, delta: float) -> String:
	var titles: PackedStringArray = []
	for biome: SeaBiome in _sea.biomes():
		var amount: float = _sea.amount(biome.id, at)
		if _inside.has(biome.id):
			_inside[biome.id] -= delta
			if amount <= Tuning.number("hud.sea_title_leave"):
				_inside.erase(biome.id)
		elif amount >= Tuning.number("hud.sea_title_enter"):
			_inside[biome.id] = Tuning.number("hud.sea_title_seconds")
		if _inside.has(biome.id) and _inside[biome.id] > 0.0:
			titles.append(biome.title)
	return "\n".join(titles)
