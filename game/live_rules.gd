class_name LiveRules
extends Node
## Lets the host switch features and turn dials while everyone plays. Every PC moves its own player,
## so everyone gets each change, and all of them when they join.

## Something was changed, here or by the host.
signal changed()

var game: Game
## Only the dials that aren't at their usual value.
var dials: Dictionary[String, float] = {}


func _init(owner_game: Game) -> void:
	name = "LiveRules"
	game = owner_game
	game.net.player_added.connect(_on_player_added)
	game.net.left.connect(_on_left)


## Host only.
func switch(feature: StringName, on: bool) -> void:
	if game.net.is_host():
		game.net.features.override(feature, on)
		_share()


## Host only. The value is kept within the dial's limits.
func turn(key: String, value: float) -> void:
	if game.net.is_host():
		var wanted: Dictionary[String, float] = dials.duplicate()
		wanted[key] = value
		_apply(wanted)
		_share()


## Host only: puts every dial and switch back as the files have them.
func back_to_usual() -> void:
	if game.net.is_host():
		game.net.features.adopt(Features.new().to_data())
		_apply({})
		_share()


func _apply(wanted: Dictionary[String, float]) -> void:
	for key: String in dials:
		Tuning.override(key, Tuning.usual(key))
	dials.clear()
	for key: String in wanted:
		# An unknown one can't come from the same version of the game.
		if not Dials.kinds().has(key):
			continue
		var value: float = Dials.within(key, wanted[key])
		if not is_equal_approx(value, Tuning.usual(key)):
			dials[key] = value
			Tuning.override(key, value)
	changed.emit()


func _share() -> void:
	_receive.rpc(game.net.features.to_data(), dials)


func _on_player_added(id: int) -> void:
	if game.net.is_host() and id != 1:
		_receive.rpc_id(id, game.net.features.to_data(), dials)


## The host's rules don't follow anyone into their next game.
func _on_left(_reason: String) -> void:
	_apply({})


@rpc("authority", "call_remote", "reliable")
func _receive(features: Dictionary, turned: Dictionary) -> void:
	game.net.features.adopt(features)
	var wanted: Dictionary[String, float] = {}
	for key: Variant in turned:
		if key is String and turned[key] is float:
			wanted[key] = turned[key]
	_apply(wanted)
