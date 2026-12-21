class_name PropEffects
extends Node
## Shows and sounds what is happening to things standing in the sea. Like PlayerEffects, it works from
## what this PC already knows, so nothing is sent and whoever joins late gets the same.

var game: Game

## For each prop with something the matter: where its effects go, and those by condition.
var _holders: Dictionary[StringName, Node3D] = {}
var _shown: Dictionary[StringName, Dictionary] = {}
var _sizes: Dictionary[StringName, float] = {}
## Height of the top of each kind of prop.
var _tops: Dictionary[StringName, float] = {}


func _init(owner_game: Game) -> void:
	name = "PropEffects"
	game = owner_game
	game.drawn.connect(_update)
	game.net.left.connect(func(_reason: String) -> void:
		for id: StringName in _holders.keys():
			_drop(id))


func _update() -> void:
	var now: Array[StringName] = game.conditions.things()
	for id: StringName in _holders.keys():
		if not id in now:
			_drop(id)
	for id: StringName in now:
		if not _holders.has(id) and not _hold(id):
			continue
		ConditionLooks.show_on(_shown[id], _holders[id], game.conditions.on_thing(id), id, _sizes[id])


## False if it isn't a prop.
func _hold(id: StringName) -> bool:
	var spot: SeaSpot = SeaThings.spot(game.ground.sea, id)
	if spot == null or not SeaThings.kinds().has(spot.rule.kind):
		return false
	_sizes[id] = SeaThings.kinds()[spot.rule.kind]["looks"]
	var holder: Node3D = Node3D.new()
	holder.position = Vector3(spot.position.x, _top(spot.rule.kind), spot.position.y)
	add_child(holder)
	_holders[id] = holder
	_shown[id] = {}
	return true


func _top(kind: StringName) -> float:
	if not _tops.has(kind):
		var top: float = 0.0
		for box: AABB in SolidShape.load_file(SeaProps.SOLID % kind).boxes:
			top = maxf(top, box.end.y)
		_tops[kind] = top
	return _tops[kind]


func _drop(id: StringName) -> void:
	_holders[id].queue_free()
	_holders.erase(id)
	_shown.erase(id)
	_sizes.erase(id)
