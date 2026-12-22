class_name ConditionWorld
extends Node
## What is the matter with everything, and why. Only the host knows the liters.
## Everyone gets the conditions when they change, late arrivals too.

const STEP: float = 0.25

var game: Game

## Host only.
var _things: Things = Things.new()
var _conditions: Dictionary[StringName, Conditions] = {}
var _since_step: float = 0.0


func _init(owner_game: Game) -> void:
	name = "Conditions"
	game = owner_game
	# Mistakes in the data stop the game at launch, not in the middle of a voyage.
	SubstanceCatalog.kinds()
	ThingCatalog.kinds()
	SeaThings.kinds()
	add_child(SeaThings.new(owner_game))
	game.net.player_added.connect(_on_player_added)
	game.net.player_removed.connect(func(id: int) -> void: _forget(player(id)))
	game.net.left.connect(func(_reason: String) -> void:
		_things.all.clear()
		_conditions.clear())


## A player's id as a thing.
static func player(player_id: int) -> StringName:
	return StringName("player/%d" % player_id)


## Never null: a thing with nothing the matter has an empty one, as does everything while this is switched off.
func on_thing(thing: StringName) -> Conditions:
	if not game.net.features.on(&"conditions"):
		return Conditions.new()
	return _conditions.get(thing, Conditions.new())


func of(player_id: int) -> Conditions:
	return on_thing(player(player_id))


## Whether a player can use things, which someone who's down can't.
func able(player_id: int) -> bool:
	return of(player_id).stat(&"hands") > 0.0


## Everything that has something the matter with it. Empty while this is switched off.
func things() -> Array[StringName]:
	var found: Array[StringName] = []
	if game.net.features.on(&"conditions"):
		found.assign(_conditions.keys())
	return found


## One of this PC's player's Stats.
func stat(stat_name: StringName) -> float:
	return of(game.net.my_id()).stat(stat_name)


## Host only: lets something take part. Its id must be permanent and unlike any other, such as "ship/1".
## Kinds are in data/things.json, and where returns its position in the world.
func add(thing: StringName, kind: StringName, where: Callable) -> void:
	_things.add(thing, kind).where = where


## Host only: it's gone, for everyone.
func remove(thing: StringName) -> void:
	_things.all.erase(thing)
	if _conditions.has(thing):
		_receive.rpc(thing, {})


## Host only: what this is touching now, so they share what's on them.
func touch(thing: StringName, others: Array[StringName]) -> void:
	if _things.all.has(thing):
		_things.all[thing].touching = others


## Host only: puts liters of substances on a thing, inside it or in its heart, such as
## pour(ConditionWorld.player(3), &"inside", {&"rum": 0.33}).
func pour(thing: StringName, place: StringName, liters: Dictionary[StringName, float]) -> void:
	if not _things.all.has(thing) or (place == &"body" and not _can_be_hurt()):
		return
	var share: float = _things.all[thing].conditions.stat(&"tender") if place == &"body" else 1.0
	for id: StringName in liters:
		_things.all[thing].matter.pour(place, id, liters[id] * share)
	_renew(thing)


## Host only: liters of whatever comes from a source, such as a fall. It hurts as much as pouring does.
func suffer(thing: StringName, source: StringName, liters: float) -> void:
	for kind: SubstanceKind in SubstanceCatalog.kinds().values():
		if kind.sources.has(source):
			pour(thing, kind.sources[source], {kind.id: liters})


## Host only: the same for what does good, which nothing dulls.
func tend(thing: StringName, source: StringName, liters: float) -> void:
	if _things.all.has(thing):
		_reach(_things.all[thing], source, liters)
		_renew(thing)


## Host only: no wounds left at all.
func heal(thing: StringName) -> void:
	if _things.all.has(thing) and _things.all[thing].matter.liters.has(&"body"):
		_things.all[thing].matter.liters[&"body"].clear()
		_renew(thing)


func _can_be_hurt() -> bool:
	return game.net.features.on(&"conditions") and game.net.features.on(&"health")


func _renew(thing: StringName) -> void:
	_things.all[thing].conditions = _things.all[thing].matter.conditions()
	_share(thing)


func _physics_process(delta: float) -> void:
	if not game.net.is_active() or not game.net.is_host() or not game.net.features.on(&"conditions"):
		return
	_since_step += delta
	if _since_step < STEP:
		return
	_since_step -= STEP
	for id: int in game.net.players:
		_soak_swimmer(id)
	for thing: Things.Thing in _things.all.values():
		thing.at = thing.where.call()
		if not _can_be_hurt() and thing.matter.liters.has(&"body"):
			thing.matter.liters[&"body"].clear()
	_things.step(STEP, {
		&"on": Tuning.number("matter.drying_speed"),
		&"inside": Tuning.number("matter.digesting_speed"),
		&"body": Tuning.number("matter.mending_speed"),
		&"heart": Tuning.number("matter.calming_speed"),
		&"contact": Tuning.number("matter.contact_speed"),
	})
	for thing: StringName in _things.all:
		_share(thing)


func _soak_swimmer(id: int) -> void:
	var state: PlayerState = game.state_of(id)
	if state == null or not _things.all.has(player(id)):
		return
	if state.mode == PlayerMotor.Mode.SWIM:
		_reach(_things.all[player(id)], &"swimming", Tuning.number("matter.sea_soaking") * STEP)


## Pours whatever comes from a source, one of SubstanceCatalog.SOURCES.
func _reach(thing: Things.Thing, source: StringName, liters: float) -> void:
	for kind: SubstanceKind in SubstanceCatalog.kinds().values():
		if kind.sources.has(source):
			thing.matter.pour(kind.sources[source], kind.id, liters)


## Tells everyone, but only when a level changed.
func _share(thing: StringName) -> void:
	var known: Conditions = _conditions.get(thing, Conditions.new())
	if _things.all[thing].conditions.levels != known.levels:
		_receive.rpc(thing, _things.all[thing].conditions.to_data())


func place_of(id: int) -> Vector3:
	var state: PlayerState = game.state_of(id)
	if state == null:
		return Vector3.INF
	var ship: Ship = game.ships.get(state.ship_id)
	return ship.pose() * state.position if ship != null else state.position


func _forget(thing: StringName) -> void:
	_things.all.erase(thing)
	_conditions.erase(thing)


func _on_player_added(id: int) -> void:
	if not game.net.is_host():
		return
	add(player(id), &"pirate", place_of.bind(id))
	if id != 1:
		for thing: StringName in _conditions:
			_receive.rpc_id(id, thing, _conditions[thing].to_data())


@rpc("authority", "call_local", "reliable")
func _receive(thing: StringName, data: Dictionary) -> void:
	if data.is_empty():
		_conditions.erase(thing)
	else:
		_conditions[thing] = Conditions.from_data(data)
