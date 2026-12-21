extends NetTestCase

const REAL_TIME := true


func _init() -> void:
	port = 28600


func _clock(net: Session) -> NetClock:
	var clock: NetClock = NetClock.new()
	clock.name = "Clock"
	clock.net = net
	add_branch(net).add_child(clock)
	return clock


func test_client_clock_matches_the_host() -> void:
	var host: Session = Session.new()
	var host_clock: NetClock = _clock(host)
	host.host(Transport.direct_host(port), "Host")
	var client: Session = Session.new()
	var client_clock: NetClock = _clock(client)
	client_clock.read_local = func() -> float: return Time.get_ticks_usec() / 1e6 + 5000.0
	check(not client_clock.is_ready(), "not ready before joining")
	client.join(Transport.direct_client("127.0.0.1", port), "Client")
	check(await until(client_clock.is_ready, 3.0), "ready soon after joining")
	await wait(1.0)
	near(client_clock.now(), host_clock.now(), 0.03, "same time")
	near(host_clock.render_time(), host_clock.now(), 0.001, "the host draws the present")
	near(client_clock.now() - client_clock.render_time(), 0.1, 0.03, "clients draw 0.1 s back, plus travel time")


func test_host_time_starts_at_zero() -> void:
	var host: Session = Session.new()
	var clock: NetClock = _clock(host)
	await wait(0.3)
	host.host(Transport.direct_host(port), "Host")
	near(clock.now(), 0.0, 0.05, "zero")
	check(clock.is_ready(), "the host is always ready")
