class_name ItemWorld
extends Node3D
## Who holds what, and what is lying around. Everyone may ask for a change, but only the host makes
## one, then tells everyone who can see it. So however requests cross, nothing is copied or lost.

## Something this PC can see has changed.
signal changed()
signal hold_opened(ship_id: int)

## Stands for your own backpack. Any other place is the ID of the ship whose hold it is.
const BACKPACK: int = 0
## The host is a little behind on where people are.
const LEEWAY: float = 1.5
## Dropped things land this far from the feet, each in another direction, so they don't overlap.
const SCATTER: float = 0.45
## Things don't land on a rail or crate beside the player, or off the edge of a dock.
const STEP: float = 0.6
const DEEPEST: float = 60.0
## Water this shallow doesn't carry things.
const SHALLOW: float = 0.3

var game: Game
var drops: Dictionary[int, DroppedItem] = {}

## The host has everyone's; others have only their own.
var _packs: Dictionary[int, Storage] = {}
var _holds: Dictionary[int, Storage] = {}
var _last_drop: int = 0
var _names: Dictionary[int, String] = {}
## Backpacks of people who left, by name, in case they come back.
var _kept: Dictionary[String, Array] = {}
var _pack_size: int = int(Tuning.number("inventory.backpack_slots"))
var _reach: float = Tuning.number("inventory.pick_up_reach")
var _hatch_reach: float = Tuning.number("inventory.hatch_reach")


func _init(owner_game: Game) -> void:
	name = "Items"
	game = owner_game
	game.net.joined.connect(_on_joined)
	game.net.left.connect(_on_left)
	game.net.player_added.connect(_on_player_added)
	game.net.player_removed.connect(_on_player_removed)
	game.drawn.connect(_draw_drops)
	# Finds any mistake in the data now, not when someone first opens a backpack.
	ItemCatalog.kinds()


# --- What this PC can see ---

func pack() -> Storage:
	return place(BACKPACK)


## Anyone's backpack on the host. Elsewhere only your own is known.
func pack_of(player: int) -> Storage:
	return _packs.get(player)


func hold(ship_id: int) -> Storage:
	return _holds.get(ship_id)


## Your backpack or a hold, or null.
func place(where: int) -> Storage:
	return _packs.get(game.net.my_id()) if where == BACKPACK else hold(where)


## How fast this player can go with what they carry, from 0 to 1.
func pace() -> float:
	var weight: float = pack().weight() if pack() != null else 0.0
	var limit: float = Tuning.number("inventory.comfortable_weight")
	return 1.0 if weight <= limit else maxf(limit / weight, Tuning.number("inventory.slowest_pace"))


## Whether this player stands at a ship's hatch.
func at_hatch(ship_id: int) -> bool:
	return game.player != null and _is_at_hatch(game.state_of(game.net.my_id()), ship_id, _hatch_reach)


## The use key does whatever is closest: the thing it would do anyway, or something here.
func choose(otherwise: Interaction) -> Interaction:
	var motor: PlayerMotor = game.player.motor
	if game.player.is_steering() or motor.mode == PlayerMotor.Mode.LADDER:
		return otherwise
	var best: Interaction = otherwise
	var closest: float = _distance_to(otherwise)
	if motor.mode == PlayerMotor.Mode.ABOARD and hold(motor.ship.state.id) != null:
		var away: float = motor.deck_position().distance_to(motor.ship.layout.points[&"hatch"])
		if away <= _hatch_reach and away < closest:
			best = Interaction.new(&"hold", motor.ship, "Open the hold")
			closest = away
	for drop: DroppedItem in drops.values():
		var away: float = _distance_between(motor.world_position(), drop)
		if away <= _reach and away < closest:
			closest = away
			if pack() != null and pack().has_room(drop.stack):
				best = Interaction.new(&"item", null, "Pick up " + drop.stack.words())
				best.target = drop.id
			else:
				best = Interaction.new(&"", null, "No room for " + drop.stack.words())
	return best


## What lies around, to point at.
func sights(_from: Vector3, _way: Vector3) -> Array[Sight]:
	var found: Array[Sight] = []
	for drop: DroppedItem in drops.values():
		found.append(Sight.new(ItemCatalog.kind(drop.stack.kind).title, drop.position, SCATTER, drop.ship))
	return found


# --- Asking. The kind is what the player saw there, so a late request can't move something else ---

func move(from: int, slot: int, to: int, to_slot: int, count: int) -> void:
	if _seen(from, slot) != &"":
		_move.rpc_id(1, from, slot, to, to_slot, count, _seen(from, slot))


func send(from: int, slot: int, to: int) -> void:
	if _seen(from, slot) != &"":
		_send.rpc_id(1, from, slot, to, _seen(from, slot))


func sort(where: int) -> void:
	_sort.rpc_id(1, where)


func drop(from: int, slot: int, count: int) -> void:
	if _seen(from, slot) != &"":
		_drop.rpc_id(1, from, slot, count, _seen(from, slot))


## Eats or drinks one from the backpack.
func use(slot: int) -> void:
	if can_use(slot):
		_use.rpc_id(1, slot, _seen(BACKPACK, slot))


## Whether what's in this slot of the backpack can be eaten or drunk.
func can_use(slot: int) -> bool:
	return game.net.features.on(&"conditions") and game.conditions.able(game.net.my_id()) and _seen(BACKPACK, slot) != &"" and not ItemCatalog.kind(_seen(BACKPACK, slot)).holds.is_empty()


func pick_up(drop_id: int) -> void:
	_pick_up.rpc_id(1, drop_id)


func _seen(where: int, slot: int) -> StringName:
	var stack: ItemStack = place(where).at(slot) if place(where) != null else null
	return stack.kind if stack != null else &""


# --- Deciding, on the host ---

@rpc("any_peer", "call_local", "reliable")
func _move(from: int, slot: int, to: int, to_slot: int, count: int, kind: StringName) -> void:
	var asker: int = multiplayer.get_remote_sender_id()
	if _may_take(asker, from, slot, kind) and _reachable(asker, to) != null:
		if Storage.move(_reachable(asker, from), slot, _reachable(asker, to), to_slot, count):
			_share(asker, [from, to])


@rpc("any_peer", "call_local", "reliable")
func _send(from: int, slot: int, to: int, kind: StringName) -> void:
	var asker: int = multiplayer.get_remote_sender_id()
	if _may_take(asker, from, slot, kind) and _reachable(asker, to) != null:
		if Storage.send(_reachable(asker, from), slot, _reachable(asker, to)):
			_share(asker, [from, to])


@rpc("any_peer", "call_local", "reliable")
func _sort(where: int) -> void:
	var asker: int = multiplayer.get_remote_sender_id()
	if _reachable(asker, where) != null:
		_reachable(asker, where).sort()
		_share(asker, [where])


@rpc("any_peer", "call_local", "reliable")
func _drop(from: int, slot: int, count: int, kind: StringName) -> void:
	var asker: int = multiplayer.get_remote_sender_id()
	var state: PlayerState = game.state_of(asker)
	if state == null or not _may_take(asker, from, slot, kind):
		return
	var stack: ItemStack = _reachable(asker, from).take(slot, count)
	if stack != null:
		_share(asker, [from])
		_put_down(stack, state)


@rpc("any_peer", "call_local", "reliable")
func _use(slot: int, kind: StringName) -> void:
	var asker: int = multiplayer.get_remote_sender_id()
	if not game.net.features.on(&"conditions") or not game.conditions.able(asker) or not _may_take(asker, BACKPACK, slot, kind) or ItemCatalog.kind(kind).holds.is_empty():
		return
	_packs[asker].take(slot, 1)
	game.conditions.pour(ConditionWorld.player(asker), &"inside", ItemCatalog.kind(kind).holds)
	_share(asker, [BACKPACK])


## Host only: something breakable landed hard, so it shows its burst and spills what it holds on
## the deck or person there. A throw, a shot or a fall all end here. The spot is relative to the
## ship, or in the world with ship_id -1. Taking the item from wherever it was is up to the caller.
func break_open(kind: StringName, spot: Vector3, ship_id: int) -> void:
	var item: ItemKind = ItemCatalog.kind(kind)
	if not game.net.is_host() or item.breaks == &"" or (ship_id >= 0 and not game.ships.has(ship_id)):
		return
	_burst.rpc(item.breaks, spot, ship_id)
	if not game.net.features.on(&"conditions"):
		return
	var ship: Ship = game.ships.get(ship_id)
	var on_deck: StringName = game.decks.at(ship_id, spot) if ship != null else &""
	var soaked: StringName = on_deck
	# Above the planks, it hit somebody, if anybody is there.
	if ship == null or spot.y - ship.layout.deck_height > Decks.FOOTING:
		var person: StringName = _player_at(ship.pose() * spot if ship != null else spot)
		if person != &"":
			soaked = person
	if soaked != &"":
		game.conditions.pour(soaked, &"on", item.holds)


## Whoever is close enough to a spot in the world to be splashed, from feet to head, or empty.
func _player_at(spot: Vector3) -> StringName:
	var found: StringName = &""
	var closest: float = Tuning.number("matter.splash_reach")
	for id: int in game.net.players:
		var state: PlayerState = game.state_of(id)
		if state == null:
			continue
		var feet: Vector3 = game.world_place(state)
		var away: float = spot.distance_to(feet + Vector3.UP * clampf(spot.y - feet.y, 0.0, ShipLayout.SWIMMER_HEIGHT))
		if away <= closest:
			closest = away
			found = ConditionWorld.player(id)
	return found


## Everyone sees it break. The spot is relative to the ship if there is one.
@rpc("authority", "call_local", "reliable")
func _burst(effect: StringName, spot: Vector3, ship_id: int) -> void:
	if ship_id >= 0 and not game.ships.has(ship_id):
		return
	var burst: CPUParticles3D = EffectCatalog.create(effect)
	burst.position += spot
	(game.ships[ship_id] if ship_id >= 0 else self as Node3D).add_child(burst)
	burst.emitting = true


@rpc("any_peer", "call_local", "reliable")
func _pick_up(drop_id: int) -> void:
	var asker: int = multiplayer.get_remote_sender_id()
	var state: PlayerState = game.state_of(asker)
	var found: DroppedItem = drops.get(drop_id)
	if not game.net.is_host() or state == null or found == null or not _packs.has(asker) or not game.conditions.able(asker):
		return
	if _distance_between(game.world_place(state), found) > _reach + LEEWAY:
		return
	var left: int = _packs[asker].add(found.stack)
	if left == found.stack.count:
		return
	_share(asker, [BACKPACK])
	if left == 0:
		_remove_drop.rpc(drop_id)
	else:
		_add_drop.rpc(drop_id, found.stack.part(left).to_data(), found.spot, _ship_id(found), found.afloat)


func _may_take(asker: int, from: int, slot: int, kind: StringName) -> bool:
	var storage: Storage = _reachable(asker, from)
	return storage != null and storage.at(slot) != null and storage.at(slot).kind == kind


## Null if the asker can't get at it. Always null on PCs that aren't the host.
func _reachable(asker: int, where: int) -> Storage:
	if not game.net.is_host():
		return null
	if where == BACKPACK:
		return _packs.get(asker)
	return hold(where) if _is_at_hatch(game.state_of(asker), where, _hatch_reach + LEEWAY) else null


## Where something put down comes to rest.
class Landing:
	extends RefCounted
	## Relative to the ship if there is one.
	var spot: Vector3
	var ship_id: int = -1
	var afloat: bool = false


func _put_down(stack: ItemStack, state: PlayerState) -> void:
	_last_drop += 1
	var landing: Landing = _landing(state, Vector3(SCATTER, 0, 0).rotated(Vector3.UP, _last_drop * 2.4))
	_add_drop.rpc(_last_drop, stack.to_data(), landing.spot, landing.ship_id, landing.afloat)


## Finds a spot that far from the player's feet, or failing that at them: on the deck, on the
## ground, or on the water.
func _landing(state: PlayerState, aside: Vector3) -> Landing:
	var found: Landing = Landing.new()
	var ship: Ship = game.ships.get(state.ship_id)
	if ship != null:
		for spot: Vector3 in [state.position + aside, state.position]:
			var deck_y: float = _surface(ship.deck.to_copy(spot)) - ship.deck.position.y
			if absf(deck_y - state.position.y) <= STEP or (spot == state.position and is_finite(deck_y)):
				found.spot = Vector3(spot.x, deck_y, spot.z)
				found.ship_id = state.ship_id
				return found
	var feet: Vector3 = game.world_place(state)
	var there: Vector3 = feet + aside
	var y: float = _surface(there)
	if not absf(y - feet.y) <= STEP:
		there = feet
		y = _surface(feet)
	found.afloat = not y > -SHALLOW
	found.spot = Vector3(there.x, 0.0 if found.afloat else y, there.z)
	return found


## The top of whatever is solid below, or -INF.
func _surface(from: Vector3) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from + Vector3.UP * STEP, from + Vector3.DOWN * DEEPEST)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	return (hit["position"] as Vector3).y if hit.has("position") else -INF


# --- For other rules, on the host ---

## Moves whatever lay on a column of land to its new top, or lets it float if that's under water.
func settle(column: Vector2i, before: int, after: int) -> void:
	for found: DroppedItem in drops.values():
		if found.ship != null or Vector2i(floori(found.spot.x), floori(found.spot.z)) != column:
			continue
		if after >= 0 if found.afloat else absf(found.spot.y - before) < 0.1:
			var floats: bool = after < -SHALLOW
			_add_drop.rpc(found.id, found.stack.to_data(), Vector3(found.spot.x, 0.0 if floats else float(after), found.spot.z), -1, floats)


## Lays something down exactly there. Only for the host. Returns its ID.
func lay(stack: ItemStack, spot: Vector3) -> int:
	_last_drop += 1
	_add_drop.rpc(_last_drop, stack.to_data(), spot, -1, false)
	return _last_drop


## Makes something lying around disappear. Only for the host.
func take_away(drop_id: int) -> void:
	if drops.has(drop_id):
		_remove_drop.rpc(drop_id)


## Takes a single one out of someone's backpack, or returns null if that kind isn't in that slot. Only for the host.
func take_one(player: int, slot: int, kind: StringName) -> ItemStack:
	if not _may_take(player, BACKPACK, slot, kind):
		return null
	var stack: ItemStack = _packs[player].take(slot, 1)
	_share(player, [BACKPACK])
	return stack


## Puts a single one into someone's backpack. Returns false if there's no room. Only for the host.
func give(player: int, stack: ItemStack) -> bool:
	if not _packs.has(player) or not _packs[player].has_room(stack):
		return false
	_packs[player].add(stack)
	_share(player, [BACKPACK])
	return true


## Something flew and came down here: on a deck, on the ground or in the water. What can break does,
## unless water caught it, and on a person it breaks right there. Only for the host.
func land(stack: ItemStack, at: Vector3, on_person: bool = false) -> void:
	var landing: Landing = _landing_below(at)
	var kind: ItemKind = ItemCatalog.kind(stack.kind)
	if kind.breaks != &"" and game.net.features.on(&"conditions") and (on_person or not landing.afloat):
		var ship: Ship = game.ships.get(landing.ship_id)
		var there: Vector3 = ship.pose().affine_inverse() * at if ship != null else at
		break_open(stack.kind, there if on_person else landing.spot, landing.ship_id)
		return
	_last_drop += 1
	_add_drop.rpc(_last_drop, stack.to_data(), landing.spot, landing.ship_id, landing.afloat)


func _landing_below(at: Vector3) -> Landing:
	var found: Landing = Landing.new()
	for ship: Ship in game.ships.values():
		if at.distance_to(ship.pose().origin) > PlayerMotor.NEARBY:
			continue
		var spot: Vector3 = ship.pose().affine_inverse() * at
		var deck_y: float = _surface(ship.deck.to_copy(spot)) - ship.deck.position.y
		if is_finite(deck_y):
			found.spot = Vector3(spot.x, deck_y, spot.z)
			found.ship_id = ship.state.id
			return found
	var y: float = _surface(at)
	found.afloat = not y > -SHALLOW
	found.spot = Vector3(at.x, 0.0 if found.afloat else y, at.z)
	return found


# --- Telling everyone ---

## Sends the new contents of these places to whoever can see them.
func _share(player: int, places: Array[int]) -> void:
	for where: int in places:
		if where != BACKPACK:
			_receive_place.rpc(where, hold(where).slots.size(), hold(where).to_data())
		elif player != 1:
			_receive_place.rpc_id(player, BACKPACK, _pack_size, _packs[player].to_data())
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func _receive_place(where: int, size: int, data: Array) -> void:
	var storage: Storage = place(where)
	if storage == null:
		storage = Storage.new(size)
		if where == BACKPACK:
			_packs[game.net.my_id()] = storage
		else:
			_holds[where] = storage
	storage.load_data(data)
	changed.emit()


## Also replaces one that is already there.
@rpc("authority", "call_local", "reliable")
func _add_drop(drop_id: int, data: Array, spot: Vector3, ship_id: int, afloat: bool) -> void:
	_forget_drop(drop_id)
	var stack: ItemStack = ItemStack.from_data(data)
	if stack == null:
		return
	# Whoever is still joining may not have heard of the ship yet.
	var ship: Ship = null
	if ship_id >= 0:
		ship = game.ships[ship_id] if game.ships.has(ship_id) else game._add_ship(ship_id)
	drops[drop_id] = DroppedItem.new(drop_id, stack, spot, ship, afloat)
	add_child(drops[drop_id])
	drops[drop_id].draw(game.clock.render_time())
	changed.emit()


@rpc("authority", "call_local", "reliable")
func _remove_drop(drop_id: int) -> void:
	_forget_drop(drop_id)
	changed.emit()


func _forget_drop(drop_id: int) -> void:
	if drops.has(drop_id):
		drops[drop_id].queue_free()
		drops.erase(drop_id)


# --- Arriving and leaving ---

func _on_joined() -> void:
	if game.net.is_host():
		for ship: Ship in game.ships.values():
			_holds[ship.state.id] = _starting(
					ship.layout.hold_slots, func(kind: ItemKind) -> int: return kind.start_in_hold)
		changed.emit()


func _on_player_added(id: int) -> void:
	if not game.net.is_host():
		return
	_names[id] = game.net.players[id].name
	var kept: Array = _kept.get(_names[id], [])
	_packs[id] = kept.pop_back() if not kept.is_empty() else _starting(
			_pack_size, func(kind: ItemKind) -> int: return kind.start_in_pack)
	if id == 1:
		return
	_receive_place.rpc_id(id, BACKPACK, _pack_size, _packs[id].to_data())
	for ship_id: int in _holds:
		_receive_place.rpc_id(id, ship_id, _holds[ship_id].slots.size(), _holds[ship_id].to_data())
	for drop: DroppedItem in drops.values():
		_add_drop.rpc_id(id, drop.id, drop.stack.to_data(), drop.spot, _ship_id(drop), drop.afloat)


func _on_player_removed(id: int) -> void:
	if game.net.is_host() and _packs.has(id):
		_kept.get_or_add(_names[id], []).append(_packs[id])
		_packs.erase(id)


func _on_left(_reason: String) -> void:
	for drop_id: int in drops.keys():
		_forget_drop(drop_id)
	_packs.clear()
	_holds.clear()
	_names.clear()
	_kept.clear()
	changed.emit()


func _starting(size: int, how_many: Callable) -> Storage:
	var storage: Storage = Storage.new(size)
	for kind: ItemKind in ItemCatalog.kinds().values():
		if how_many.call(kind) > 0:
			storage.add(ItemStack.new(kind.id, how_many.call(kind)))
	return storage


# --- Helpers ---

func _draw_drops() -> void:
	var time: float = game.clock.render_time()
	for drop: DroppedItem in drops.values():
		drop.draw(time)


func _is_at_hatch(state: PlayerState, ship_id: int, reach: float) -> bool:
	if state == null or state.ship_id != ship_id or not game.ships.has(ship_id):
		return false
	return state.position.distance_to(game.ships[ship_id].layout.points[&"hatch"]) <= reach


## Swimmers' feet hang far below what floats beside them, so height counts for less.
func _distance_between(feet: Vector3, drop: DroppedItem) -> float:
	var away: Vector3 = drop.position - feet
	away.y = maxf(absf(away.y) - 1.0, 0.0)
	return away.length()


func _distance_to(interaction: Interaction) -> float:
	var motor: PlayerMotor = game.player.motor
	match interaction.kind:
		&"wheel", &"sail", &"anchor":
			return motor.deck_position().distance_to(interaction.ship.layout.points[interaction.kind])
		&"bell":
			return motor.world_position().distance_to(game.ground.bell_position())
		&"ladder":
			return 1.0
	return INF


func _ship_id(drop: DroppedItem) -> int:
	return drop.ship.state.id if drop.ship != null else -1
