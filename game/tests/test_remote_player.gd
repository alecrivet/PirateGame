extends TestCase
## How other people's pirates look when some of their updates get lost.

const FRAME: float = 1.0 / 60.0
const SEND: float = 0.05
const WALK: float = 4.0
## What NetClock leaves between an update's time and drawing it, plus the usual wait for the update.
const ARRIVES_AFTER: float = 0.05
const DRAWN_AFTER: float = 0.15

var _remote: RemotePlayer


func before_each() -> void:
	_remote = RemotePlayer.new()
	add_child(_remote)


func after_each() -> void:
	_remote.queue_free()


func _state(time: float, position: Vector3) -> PlayerState:
	var state: PlayerState = PlayerState.new()
	state.id = 2
	state.time = time
	state.ship_id = -1
	state.speed = WALK
	state.position = position
	return state


## Plays updates back at 60 frames a second. Returns the fastest movement between two frames, in m/s.
func _fastest(path: Callable, lost: Array[int], seconds: float) -> float:
	var fastest: float = 0.0
	var sent: int = 0
	var before: Vector3 = Vector3.INF
	for frame: int in int(seconds / FRAME):
		var now: float = frame * FRAME
		while sent * SEND + ARRIVES_AFTER <= now:
			if not sent in lost:
				_remote.push(_state(sent * SEND, path.call(sent * SEND)))
			sent += 1
		_remote.draw(now - DRAWN_AFTER, FRAME)
		if _remote.latest != null and now > 0.3:
			if before != Vector3.INF:
				fastest = maxf(fastest, before.distance_to(_remote.position) / FRAME)
			before = _remote.position
	return fastest


## Walks east for a second, then turns straight back.
func _there_and_back(time: float) -> Vector3:
	return Vector3(WALK * (1.0 - absf(time - 1.0)), 0.0, 0.0)


func test_lost_updates_around_a_turn_do_not_cause_a_jump() -> void:
	for first: int in range(17, 23):
		before_each()
		var fastest: float = _fastest(_there_and_back, [first, first + 1, first + 2], 2.0)
		check(fastest < WALK * 2.0, "lost %d to %d: %.1f m/s" % [first, first + 2, fastest])
		after_each()
	before_each()


func test_ends_up_in_the_right_place_after_lost_updates() -> void:
	_fastest(_there_and_back, [20, 21, 22], 1.8)
	near(_remote.position.x, _there_and_back(1.8 - FRAME - DRAWN_AFTER).x, 0.01, "caught up")


func test_real_teleports_are_not_smoothed() -> void:
	_remote.push(_state(0.0, Vector3.ZERO))
	_remote.draw(0.0, FRAME)
	_remote.push(_state(0.05, Vector3(200, 0, 0)))
	_remote.push(_state(0.10, Vector3(200, 0, 0)))
	_remote.draw(0.1, FRAME)
	near(_remote.position.x, 200.0, 0.01, "arrived at once")


func test_a_still_player_does_not_move() -> void:
	near(_fastest(func(_time: float) -> Vector3: return Vector3(3, 1, 3), [5, 6, 7, 12], 1.5), 0.0, 0.0001, "speed")


func test_catching_up_follows_the_time_drawn_not_the_frame_rate() -> void:
	_fastest(_there_and_back, [20, 21, 22], 1.25)
	var before: Vector3 = _remote.position
	# The PC paused in the middle of the last frame, so hardly any time passed until this one.
	_remote.draw(1.25 - FRAME - DRAWN_AFTER + 0.001, FRAME)
	check(before.distance_to(_remote.position) < WALK * 2.0 * 0.001 + 0.0001,
			"moved %.1f mm in 1 ms" % (before.distance_to(_remote.position) * 1000.0))
