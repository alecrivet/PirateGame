extends GameTestCase
## Record the actual deliveries on each peer, including anything received before spawn.

const REAL_TIME := true


func _init() -> void:
	port = 33700


func after_each() -> void:
	await super.after_each()
	Tuning.reload()


func _listen(game: Game) -> Array:
	var lines: Array = []
	game.chat.received.connect(func(id: int, speaker: String, text: String, nearby: bool, replay: bool) -> void:
		lines.append([id, speaker, text, nearby, replay]))
	return lines


func test_nearby_stays_local_and_crew_reaches_the_whole_sea() -> void:
	var games: Array[Game] = await _start(2)
	var sender: Game = games[1]
	var far: Game = games[2]
	var id: int = sender.net.my_id()
	var aboard: Array = _listen(sender)
	var swimming: Array = _listen(host)
	var distant: Array = _listen(far)
	# A pirate aboard and a swimmer beside the ship have very different local coordinates.
	host.ships[Game.SLOOP].state.position = Vector2(300, -100)
	host.player.place(Transform3D(Basis.IDENTITY, Vector3(305, 0, -100)))
	far.return_to_dock()
	check(await until(func() -> bool:
		var state: PlayerState = host.state_of(far.net.my_id())
		return state != null and state.ship_id == -1 and host.state_of(id) != null, 5.0), "positions known")
	sender.chat.say("/me waves", true)
	sender.chat.say("[b]¡Ahoy! 海[/b]")
	check(await until(func() -> bool: return aboard.size() >= 2 and distant.size() >= 1, 5.0), "delivered")
	var crew: Array = [id, "Client0", "[b]¡Ahoy! 海[/b]", false, false]
	equal(aboard, [[id, "Client0", "/me waves", true, false], crew], "one echo per accepted line")
	equal(swimming, aboard, "nearby in world space")
	equal(distant, [crew], "no nearby traffic reaches a distant peer")


func test_replay_keeps_departed_names_and_excludes_nearby_speech() -> void:
	Tuning.override("chat.history", 2)
	var games: Array[Game] = await _start(1)
	var id: int = games[1].net.my_id()
	var lines: Array = _listen(host)
	host.chat.say("old")
	games[1].chat.say("bye")
	check(await until(func() -> bool: return lines.size() == 2, 5.0), "two speakers")
	games[1].net.leave()
	check(await until(func() -> bool: return not host.net.players.has(id), 5.0), "sender left")
	host.chat.say("new")
	host.chat.say("secret", true)
	var late: Game = _join(true, "Late")
	var replay: Array = _listen(late)
	check(await until(func() -> bool: return late.player != null, 5.0), "late arrival")
	equal(replay, [[id, "Client0", "bye", false, true], [host.net.my_id(), "Host", "new", false, true]],
			"only the last two public lines, in order, with their original names")
	equal(lines.size(), 4, "the host does not receive the replay")


func test_host_applies_the_speakers_stat_and_rejects_spam() -> void:
	var games: Array[Game] = await _start(1)
	var client: Game = games[1]
	var lines: Array = _listen(host)
	var echoes: Array = _listen(client)
	host.conditions.pour(ConditionWorld.player(client.net.my_id()), &"inside", {&"rum": 1.0})
	var phrase: String = "/me sings six sea shanties"
	var count: int = int(Tuning.number("chat.per_second"))
	for i: int in count + 1:
		client.chat.say(phrase)
	check(await until(func() -> bool: return echoes.size() >= count, 5.0), "heard back from the host")
	host.chat.say(phrase)
	check(await until(func() -> bool: return echoes.size() == lines.size(), 5.0), "host speaks too")
	equal(lines.size(), count + 1, "the burst limit is per sender")
	equal(echoes, lines, "everyone gets the same words")
	if not lines.is_empty():
		check(lines.front()[2] != phrase, "the client slurred")
		equal(lines.back()[2], phrase, "the host did not")


func test_a_fresh_session_has_no_previous_crew_history() -> void:
	await _start(0)
	host.chat.say("previous crew")
	host.net.leave()
	await get_tree().process_frame
	host.net.host(Transport.direct_host(port), "Host")
	var guest: Game = _join(true, "Guest")
	var lines: Array = _listen(guest)
	check(await until(func() -> bool: return guest.player != null, 5.0), "new crew arrived")
	host.chat.say("new crew")
	check(await until(func() -> bool: return not lines.is_empty(), 5.0), "heard the new host")
	equal(lines, [[host.net.my_id(), "Host", "new crew", false, false]], "no stale lines")
