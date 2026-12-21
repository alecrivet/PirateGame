class_name NetClock
extends Node
## The game time everyone shares, in seconds since the host started.
## This is the only game code that reads the PC's own clock.

const PING_SECONDS: float = 0.5
const FIRST_PINGS_SECONDS: float = 0.1
const FIRST_PINGS: int = 5
## Clients draw this far in the past, plus the time messages take, so there is always a next update to move toward.
const DRAW_DELAY: float = 0.1
## Updates about other players also wait for the host's next send.
const RELAY_DELAY: float = 0.05

var net: Session:
	set(value):
		net = value
		net.joined.connect(_on_joined)
		net.left.connect(func(_reason: String) -> void: _sync = ClockSync.new())
## Tests replace this.
var read_local: Callable = func() -> float: return Time.get_ticks_usec() / 1e6

var _sync: ClockSync = ClockSync.new()
var _started: float = 0.0
var _draw_delay: float = DRAW_DELAY
var _last_advance: float = 0.0
var _next_ping: float = 0.0
var _pings: int = 0


## The host's game time.
func now() -> float:
	return _local() - _started if net.is_host() else _local() + _sync.offset()


## The moment to draw. The ocean, ships and other players must all use this.
func render_time() -> float:
	return now() if net.is_host() else now() - _draw_delay


## When a message sent now will reach the host. Updates about this player are stamped with it.
func arrival_time() -> float:
	return now() + (0.0 if net.is_host() else _sync.one_way_delay())


## The moment to draw other players. Their updates travel farther than the host's, so it's a little earlier.
## They're drawn relative to their ship, so this doesn't move them on deck.
func others_time() -> float:
	return now() - DRAW_DELAY if net.is_host() else render_time() - RELAY_DELAY


func is_ready() -> bool:
	return net.is_host() or _sync.is_ready()


func round_trip() -> float:
	return _sync.one_way_delay() * 2.0


func _process(_delta: float) -> void:
	if net == null or not net.is_active() or net.is_host() or net.players.is_empty():
		return
	var local: float = _local()
	var passed: float = local - _last_advance
	_last_advance = local
	_sync.advance(passed)
	_draw_delay = move_toward(_draw_delay, DRAW_DELAY + _sync.one_way_delay(), passed * ClockSync.MAX_DRIFT)
	if local >= _next_ping:
		_pings += 1
		_next_ping = local + (FIRST_PINGS_SECONDS if _pings < FIRST_PINGS else PING_SECONDS)
		_ping.rpc_id(1, local)


func _on_joined() -> void:
	_started = _local()
	_last_advance = _local()
	_next_ping = 0.0
	_pings = 0


func _local() -> float:
	return read_local.call()


@rpc("any_peer", "call_remote", "unreliable")
func _ping(sent: float) -> void:
	if net.is_host():
		_pong.rpc_id(multiplayer.get_remote_sender_id(), sent, now())


@rpc("authority", "call_remote", "unreliable")
func _pong(sent: float, host_time: float) -> void:
	var first: bool = not _sync.is_ready()
	_sync.add_sample(sent, host_time, _local())
	if first:
		_draw_delay = DRAW_DELAY + _sync.one_way_delay()
