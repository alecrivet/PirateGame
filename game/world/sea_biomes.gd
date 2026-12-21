class_name SeaBiomes
extends RefCounted
## Which biomes the sea has where, worked out from the seed. Every biome lies in patches of its own,
## unaware of the others, so where two patches overlap the sea is both at once.
## Nothing changes after it is made, so any thread may ask it anything at any time.

## Noise from the rim of a patch to the thick of it. Higher makes borders wider.
const RIM: float = 0.15
## Meters over which biomes set in, once clear of the dock.
const FADE: float = 40.0
## Squares along each side of the sample that finds how high the noise must be to cover the right share.
const SAMPLE: int = 64
## Directions in which there must be room around a thing.
const AROUND: int = 8


class Patches:
	var biome: SeaBiome
	var noise: FastNoiseLite
	## Noise at the rim of a patch.
	var rim: float


var _seed: int
var _dock: Vector2
var _is_land: Callable
var _patches: Dictionary[StringName, Patches] = {}
## Every prop, the one that needs the most room first.
var _props: Array[SeaRule] = []


## is_land is func(point: Vector2, draft: float) -> bool, true where the seabed or land rises above -draft.
## It must not depend on anything players can change, or things would move.
func _init(world_seed: int, dock: Vector2, is_land: Callable, biomes: Dictionary[StringName, SeaBiome]) -> void:
	_seed = world_seed
	_dock = dock
	_is_land = is_land
	for id: StringName in biomes:
		var patches: Patches = Patches.new()
		patches.biome = biomes[id]
		patches.noise = FastNoiseLite.new()
		patches.noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		patches.noise.seed = hash([world_seed, "sea", String(id)])
		patches.noise.frequency = 1.0 / patches.biome.patch_size
		patches.noise.fractal_octaves = 2
		patches.rim = _rim_for(patches)
		_patches[id] = patches
		_props.append_array(patches.biome.props)
	_props.sort_custom(func(a: SeaRule, b: SeaRule) -> bool:
		return [-a.room, String(a.biome), String(a.kind)] < [-b.room, String(b.biome), String(b.kind)])


## A sea with no biomes in it.
static func plain() -> SeaBiomes:
	return SeaBiomes.new(0, Vector2.ZERO, func(_point: Vector2, _draft: float) -> bool: return false, {})


func biomes() -> Array[SeaBiome]:
	var found: Array[SeaBiome] = []
	for patches: Patches in _patches.values():
		found.append(patches.biome)
	return found


## How much of a biome there is at a place, from 0 to 1. Several can be 1 at once.
func amount(id: StringName, at: Vector2) -> float:
	var patches: Patches = _patches[id]
	var away: float = at.distance_to(_dock) - patches.biome.clear_of_dock
	if away <= 0.0:
		return 0.0
	return smoothstep(patches.rim, patches.rim + RIM, patches.noise.get_noise_2dv(at)) * smoothstep(0.0, FADE, away)


## How fast ships go here, as a share of their usual speed.
func ship_pace(at: Vector2) -> float:
	var pace: float = 1.0
	for id: StringName in _patches:
		pace *= lerpf(1.0, _patches[id].biome.ship_pace, amount(id, at))
	return pace


func swim_pace(at: Vector2) -> float:
	var pace: float = 1.0
	for id: StringName in _patches:
		pace *= lerpf(1.0, _patches[id].biome.swim_pace, amount(id, at))
	return pace


## What the seed puts in one square of a rule's grid, or null.
func spot_in(rule: SeaRule, square: Vector2i) -> SeaSpot:
	var spot: SeaSpot = _wanted_in(rule, square)
	return null if spot == null or not _has_room(rule, spot.position) or _gives_way(spot) else spot


## What the seed would put there if nothing were in the way.
func _wanted_in(rule: SeaRule, square: Vector2i) -> SeaSpot:
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = hash([_seed, "sea", String(rule.biome), String(rule.kind), square.x, square.y])
	var spot: SeaSpot = SeaSpot.new()
	spot.rule = rule
	spot.square = square
	# Only the middle half of the square, so neighbors keep their distance.
	spot.position = (Vector2(square) + Vector2(chance.randf_range(0.25, 0.75), chance.randf_range(0.25, 0.75))) * rule.spacing
	spot.turn = chance.randf() * TAU
	return null if chance.randf() >= rule.chance * amount(rule.biome, spot.position) else spot


## True if a prop of a kind that needs more room is too close. Creatures give way to every prop.
## Each kind only looks at the kinds before it, so everyone gets the same answer in any order.
func _gives_way(spot: SeaSpot) -> bool:
	for other: SeaRule in _props:
		if other.biome == spot.rule.biome and other.kind == spot.rule.kind:
			return false
		var apart: float = spot.rule.room + other.room
		var first: Vector2i = Vector2i(((spot.position - Vector2.ONE * apart) / other.spacing).floor())
		var last: Vector2i = Vector2i(((spot.position + Vector2.ONE * apart) / other.spacing).floor())
		for x: int in range(first.x, last.x + 1):
			for z: int in range(first.y, last.y + 1):
				var there: SeaSpot = _wanted_in(other, Vector2i(x, z))
				if there != null and there.position.distance_to(spot.position) < apart and spot_in(other, there.square) != null:
					return true
	return false


## Everything a rule puts within this distance of a place.
func spots_near(rule: SeaRule, at: Vector2, reach: float) -> Array[SeaSpot]:
	var found: Array[SeaSpot] = []
	var first: Vector2i = Vector2i(((at - Vector2.ONE * reach) / rule.spacing).floor())
	var last: Vector2i = Vector2i(((at + Vector2.ONE * reach) / rule.spacing).floor())
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			var spot: SeaSpot = spot_in(rule, Vector2i(x, z))
			if spot != null and spot.position.distance_to(at) <= reach:
				found.append(spot)
	return found


func _has_room(rule: SeaRule, at: Vector2) -> bool:
	if _is_land.call(at, rule.depth):
		return false
	for i: int in AROUND:
		if _is_land.call(at + Vector2.from_angle(TAU * i / AROUND) * rule.room, rule.depth):
			return false
	return true


## The noise that just the right share of the sea is above.
func _rim_for(patches: Patches) -> float:
	var found: PackedFloat32Array = []
	for x: int in SAMPLE:
		for z: int in SAMPLE:
			found.append(patches.noise.get_noise_2d(x * patches.biome.patch_size, z * patches.biome.patch_size))
	found.sort()
	return found[mini(roundi((1.0 - patches.biome.share) * found.size()), found.size() - 1)]
