class_name Rescue
extends Node
## Falls, friends hauling each other up, and waking at the dock when nobody does.
## The host decides. What hurts, and what being down stops, is all in the data.

## A friend's hand is this much longer than usual, as the host is a little behind on where people are.
const LEEWAY: float = 1.0
## The host believes no fall longer than this.
const HIGHEST: float = 100.0

var game: Game

## How long each helpless player has been so. Every PC counts, to show it.
var _helpless_for: Dictionary[int, float] = {}


func _init(owner_game: Game) -> void:
	name = "Rescue"
	game = owner_game
	game.net.player_removed.connect(func(id: int) -> void: _helpless_for.erase(id))
	game.net.left.connect(func(_reason: String) -> void: _helpless_for.clear())


func helpless(player: int) -> bool:
	return game.conditions.of(player).stat(&"helpless") > 0.0


## Seconds until this player wakes at the dock, if nobody comes.
func seconds_left(player: int) -> float:
	return maxf(_limit(player) - _helpless_for.get(player, 0.0), 0.0)


## Someone to help comes before whatever else the use key would do, except at the wheel.
func choose(otherwise: Interaction) -> Interaction:
	var own: int = game.net.my_id()
	if not game.conditions.able(own):
		return Interaction.new()
	if game.player.is_steering():
		return otherwise
	var place: Vector3 = game.player.motor.world_position()
	var closest: float = Tuning.number("player.reach")
	var best: Interaction = otherwise
	for id: int in game.remotes:
		var state: PlayerState = game.state_of(id)
		if state == null or not helpless(id) or not game.net.players.has(id):
			continue
		var away: float = place.distance_to(game.world_place(state))
		if away <= closest:
			closest = away
			best = Interaction.new(&"help", null, "Haul %s up" % game.net.players[id].name)
			best.target = id
	return best


## Asks to help someone up.
func help_up(player: int) -> void:
	_help.rpc_id(1, player)


## This PC's player came down from this high.
func fell(meters: float) -> void:
	if meters > _safe_height():
		_fell.rpc_id(1, meters)


## Nobody is hurt by their own jump, however high the host has turned it up.
func _safe_height() -> float:
	return maxf(Tuning.number("matter.safe_fall_height"), Tuning.number("player.jump_height") * 2.0)


@rpc("any_peer", "call_local", "reliable")
func _fell(meters: float) -> void:
	if not game.net.is_host() or not is_finite(meters):
		return
	var over: float = minf(meters, HIGHEST) - _safe_height()
	if over > 0.0:
		var thing: StringName = ConditionWorld.player(multiplayer.get_remote_sender_id())
		game.conditions.suffer(thing, &"falling", over * Tuning.number("matter.fall_bruising"))


@rpc("any_peer", "call_local", "reliable")
func _help(player: int) -> void:
	var helper: int = multiplayer.get_remote_sender_id()
	var from: PlayerState = game.state_of(helper)
	var to: PlayerState = game.state_of(player)
	if not game.net.is_host() or helper == player or from == null or to == null:
		return
	if not game.conditions.able(helper) or not helpless(player):
		return
	if game.world_place(from).distance_to(game.world_place(to)) > Tuning.number("player.reach") + LEEWAY:
		return
	game.conditions.tend(ConditionWorld.player(player), &"helping", Tuning.number("matter.helping_hand"))


## A short wait alone, and a longer one while a friend could still come.
func _limit(player: int) -> float:
	for other: int in game.net.players:
		if other != player and game.state_of(other) != null and game.conditions.able(other):
			return Tuning.number("matter.give_up_seconds")
	return Tuning.number("matter.alone_seconds")


func _physics_process(delta: float) -> void:
	if not game.net.is_active():
		return
	for id: int in game.net.players:
		if not helpless(id):
			_helpless_for.erase(id)
			continue
		_helpless_for[id] = _helpless_for.get(id, 0.0) + delta
		if game.net.is_host() and seconds_left(id) <= 0.0:
			_helpless_for.erase(id)
			game.conditions.heal(ConditionWorld.player(id))
			_wake.rpc_id(id)
	if game.net.is_host():
		_free_wheels()


## Nobody steers without hands.
func _free_wheels() -> void:
	for ship_id: int in game.controls:
		var holder: int = game.ships[ship_id].state.wheel_holder
		if holder != 0 and not game.conditions.able(holder):
			game.controls[ship_id].use(holder, &"wheel")


@rpc("authority", "call_local", "reliable")
func _wake() -> void:
	game.return_to_dock()
