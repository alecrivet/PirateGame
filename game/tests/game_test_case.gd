class_name GameTestCase
extends NetTestCase
## Whole games talking to each other in one process, on flat ground.

var host: Game


func after_each() -> void:
	await super.after_each()
	await wait(0.1)


## NetTestCase expects a branch with a node called Net, which every Game has.
func _game(aboard: bool) -> Game:
	var game: Game = Game.new()
	game.start_aboard = aboard
	add_game_branch(game)
	return game


func _start(clients: int, aboard: bool = true) -> Array[Game]:
	host = _game(aboard)
	host.net.host(Transport.direct_host(port), "Host")
	var games: Array[Game] = [host]
	for i: int in clients:
		games.append(_join(aboard, "Client%d" % i))
	for game: Game in games:
		check(await until(func() -> bool: return game.player != null, 5.0), "%s started" % game.net.my_id())
	return games


func _join(aboard: bool, title: String) -> Game:
	var game: Game = _game(aboard)
	game.net.join(Transport.direct_client("127.0.0.1", port), title)
	return game


func _sail_away() -> void:
	host.ships[1].state.position = Vector2(300, -100)
	host.ships[1].state.speed = 10.0
	host.controls[1]._sail_setting = 2
	host.ships[1].state.sail = 1.0
	host.ships[1].state.anchored = false
