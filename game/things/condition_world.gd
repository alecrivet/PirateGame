class_name ConditionWorld
extends Node
## What is the matter with every player. The host decides and tells everyone, late arrivals too.

var game: Game

var _players: Dictionary[int, Conditions] = {}


func _init(owner_game: Game) -> void:
	name = "Conditions"
	game = owner_game
	# Mistakes in conditions.json or effects.json stop the game at launch, not in the middle of a voyage.
	ConditionCatalog.kinds()
	game.net.player_added.connect(_on_player_added)
	game.net.player_removed.connect(func(id: int) -> void: _players.erase(id))
	game.net.left.connect(func(_reason: String) -> void: _players.clear())


## Never null: someone with nothing the matter has an empty one, as does everyone while this is switched off.
func of(player_id: int) -> Conditions:
	if not game.net.features.on(&"conditions"):
		return Conditions.new()
	return _players.get(player_id, Conditions.new())


func now() -> float:
	return game.clock.now()


## One of this PC's player's Stats.
func stat(stat_name: StringName) -> float:
	return of(game.net.my_id()).stat(stat_name, now())


## Host only: adds or takes away levels, such as {"drunk": 1}.
func change(player_id: int, changes: Dictionary[StringName, int]) -> void:
	var conditions: Conditions = of(player_id)
	conditions.change_all(changes, now())
	_receive.rpc(player_id, conditions.to_data())


func _physics_process(_delta: float) -> void:
	if not game.net.is_active() or not game.net.is_host() or not game.net.features.on(&"conditions"):
		return
	for id: int in game.net.players:
		var state: PlayerState = game.state_of(id)
		if state == null:
			continue
		for kind: ConditionKind in ConditionCatalog.kinds().values():
			# Topped up at half time, so a long swim isn't a message every step.
			if _causes(kind.source, state) and of(id).remaining(kind.id, now()) < kind.seconds / 2.0:
				change(id, {kind.id: 1})


func _causes(source: StringName, state: PlayerState) -> bool:
	return source == &"swimming" and state.mode == PlayerMotor.Mode.SWIM


func _on_player_added(id: int) -> void:
	if game.net.is_host() and id != 1:
		for other: int in _players:
			_receive.rpc_id(id, other, _players[other].to_data())


@rpc("authority", "call_local", "reliable")
func _receive(player_id: int, data: Dictionary) -> void:
	_players[player_id] = Conditions.from_data(data)
