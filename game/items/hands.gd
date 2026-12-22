class_name Hands
extends Node
## What everyone holds: whatever lies in the hotbar slot they chose. The host looks it up in their
## backpack, so nobody can hold what they don't have.

var game: Game

## The item in each player's hand. Players with empty hands aren't in it.
var _held: Dictionary[int, StringName] = {}
## Host only: the slot each player chose.
var _slots: Dictionary[int, int] = {}


func _init(owner_game: Game) -> void:
	name = "Hands"
	game = owner_game
	game.items.changed.connect(_look_again)
	game.net.player_added.connect(_on_player_added)
	game.net.player_removed.connect(_on_player_removed)
	game.net.left.connect(func(_reason: String) -> void:
		_held.clear()
		_slots.clear())
	game.started.connect(func() -> void: _show(game.net.my_id()))


## The item a player holds, or &"".
func held_by(player: int) -> StringName:
	return _held.get(player, &"")


## Host only: the backpack slot this player holds something from.
func slot_of(player: int) -> int:
	return _slots.get(player, 0)


## This player holds what is in this backpack slot from now on.
func choose(slot: int) -> void:
	if game.net.is_active():
		_choose.rpc_id(1, slot)


@rpc("any_peer", "call_local", "reliable")
func _choose(slot: int) -> void:
	if game.net.is_host():
		_slots[multiplayer.get_remote_sender_id()] = slot
		_look_again()


func _look_again() -> void:
	if not game.net.is_host():
		return
	for player: int in game.net.players:
		var pack: Storage = game.items.pack_of(player)
		var slot: int = slot_of(player)
		var stack: ItemStack = pack.at(slot) if pack != null and slot >= 0 and slot < pack.slots.size() else null
		var kind: StringName = stack.kind if stack != null else &""
		if kind != held_by(player):
			_receive_held.rpc(player, kind)


@rpc("authority", "call_local", "reliable")
func _receive_held(player: int, kind: StringName) -> void:
	if kind == &"":
		_held.erase(player)
	else:
		_held[player] = kind
	_show(player)


func _show(player: int) -> void:
	var visual: PirateVisual = game.visual_of(player)
	if visual != null:
		visual.hold(held_by(player))


func _on_player_added(id: int) -> void:
	_show(id)
	if game.net.is_host():
		_look_again()
		if id != 1:
			for player: int in _held:
				_receive_held.rpc_id(id, player, _held[player])


func _on_player_removed(id: int) -> void:
	_held.erase(id)
	_slots.erase(id)
