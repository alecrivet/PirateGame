extends TestCase
## Real sessions talking over localhost, all inside one process.

const REAL_TIME := true
const SHARDS := 4

var _port: int = 28100 + 100 * int(Options.number("shard"))
var _branches: Array[Node] = []


func before_each() -> void:
	_port += 1


func after_each() -> void:
	for branch: Node in _branches:
		branch.get_node("Net").leave()
		get_tree().set_multiplayer(null, branch.get_path())
		branch.queue_free()
	_branches.clear()
	await get_tree().process_frame


## Each session gets its own branch of the tree with its own network connection.
func _session() -> Session:
	var branch: Node = Node.new()
	add_child(branch)
	_branches.append(branch)
	var api: SceneMultiplayer = SceneMultiplayer.new()
	get_tree().set_multiplayer(api, branch.get_path())
	var session: Session = Session.new()
	session.name = "Net"
	branch.add_child(session)
	return session


func _hosted(player_name: String = "Host") -> Session:
	var session: Session = _session()
	session.host(Transport.direct_host(_port), player_name)
	return session


func _joining(player_name: String) -> Session:
	var session: Session = _session()
	session.join(Transport.direct_client("127.0.0.1", _port), player_name)
	return session


func _names(session: Session) -> Array:
	var names: Array = session.players.values().map(func(p: PlayerInfo) -> String: return p.name)
	names.sort()
	return names


func _reason_after(session: Session, seconds: float) -> String:
	var reasons: Array[String] = []
	session.left.connect(func(reason: String) -> void: reasons.append(reason))
	await until(func() -> bool: return not reasons.is_empty(), seconds)
	return reasons[0] if reasons.size() == 1 else "left %d times" % reasons.size()


func test_join_shares_names_and_colors() -> void:
	var host: Session = _hosted("Anne")
	var client: Session = _joining("Jack")
	check(await until(func() -> bool: return client.players.size() == 2, 5.0), "client joined")
	equal(_names(host), ["Anne", "Jack"], "host roster")
	equal(_names(client), ["Anne", "Jack"], "client roster")
	check(host.is_host() and not client.is_host(), "only one is the host")
	var mine: PlayerInfo = client.players[client.my_id()]
	equal(mine.name, "Jack", "own entry")
	check(mine.color_index != client.players[1].color_index, "colors differ")


func test_wrong_version_is_refused() -> void:
	_hosted()
	var client: Session = _session()
	client.version = "0.0.9"
	client.join(Transport.direct_client("127.0.0.1", _port), "Old")
	equal(await _reason_after(client, 5.0),
			"This game is version 0.0.9. The host has %s." % Session.VERSION, "reason")


func test_eleventh_player_is_refused() -> void:
	var host: Session = _hosted()
	for i: int in 9:
		_joining("P%d" % i)
	check(await until(func() -> bool: return host.players.size() == 10, 10.0), "ten players fit")
	equal(await _reason_after(_joining("Late"), 5.0), "This game is full (10 players).", "reason")
	equal(host.players.size(), 10, "still ten")
	var colors: Dictionary = {}
	for player: PlayerInfo in host.players.values():
		colors[player.color_index] = true
	equal(colors.size(), 10, "ten different colors")


func test_host_leaving_ends_client_session() -> void:
	var host: Session = _hosted()
	var client: Session = _joining("Jack")
	await until(func() -> bool: return client.players.size() == 2, 5.0)
	host.leave.call_deferred()
	equal(await _reason_after(client, 6.0), "The host closed the game.", "reason")
	equal(client.players.size(), 0, "roster is cleared")


func test_unreachable_host_reports_reason() -> void:
	equal(await _reason_after(_joining("Lost"), 6.0), "Couldn't reach the host.", "reason")


func test_silent_player_is_dropped() -> void:
	var host: Session = _hosted()
	var client: Session = _joining("Jack")
	await until(func() -> bool: return host.players.size() == 2, 5.0)
	# A crashed game stops talking without saying goodbye.
	client.process_mode = Node.PROCESS_MODE_DISABLED
	client.muted = true
	check(await until(func() -> bool: return host.players.size() == 1, 6.0), "dropped within 6 s")


func test_leaving_frees_the_color() -> void:
	var host: Session = _hosted()
	var first: Session = _joining("A")
	await until(func() -> bool: return host.players.size() == 2, 5.0)
	var color: int = host.players[first.my_id()].color_index
	first.leave()
	check(await until(func() -> bool: return host.players.size() == 1, 5.0), "left cleanly")
	var second: Session = _joining("B")
	await until(func() -> bool: return second.players.size() == 2, 5.0)
	equal(second.players[second.my_id()].color_index, color, "color reused")


func test_garbage_greeting_does_not_break_the_host() -> void:
	var host: Session = _hosted()
	for junk: PackedByteArray in [PackedByteArray([1, 2, 3]), "[]".to_utf8_buffer(), "{\"name\":5}".to_utf8_buffer()]:
		var branch: Node = Node.new()
		add_child(branch)
		var api: SceneMultiplayer = SceneMultiplayer.new()
		get_tree().set_multiplayer(api, branch.get_path())
		api.auth_callback = func(_id: int, _data: PackedByteArray) -> void: pass
		api.peer_authenticating.connect(func(id: int) -> void: api.send_auth(id, junk))
		api.multiplayer_peer = Transport.direct_client("127.0.0.1", _port)
		await wait(0.5)
		api.multiplayer_peer.close()
		get_tree().set_multiplayer(null, branch.get_path())
		branch.queue_free()
	equal(host.players.size(), 1, "junk players were not added")
