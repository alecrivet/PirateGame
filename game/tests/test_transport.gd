extends TestCase


func after_each() -> void:
	Transport.steam = Transport.find_steam()


func test_missing_add_on_gives_a_message_not_a_crash() -> void:
	Transport.steam = null
	equal(Transport.steam_start(),
			"This copy of the game was built without Steam. Join by address instead.", "message")
	equal(Transport.steam_id(), 0, "no id")
	check(Transport.steam_host() == null and Transport.steam_client(123) == null, "no connections")


func test_steam_not_running_gives_a_message() -> void:
	Transport.steam = FakeSteam.new(2)
	equal(Transport.steam_start(), "Steam isn't running. Start Steam, or join by address.", "message")


func test_other_steam_failure_passes_on_the_reason() -> void:
	Transport.steam = FakeSteam.new(3)
	equal(Transport.steam_start(), "Steam didn't start: because", "message")


func test_ready_steam_gives_no_message_and_an_id() -> void:
	Transport.steam = FakeSteam.new(0)
	equal(Transport.steam_start(), "", "message")
	equal(Transport.steam_id(), 76561190000000001, "id")


func test_busy_port_returns_null() -> void:
	var first: MultiplayerPeer = Transport.direct_host(28900)
	check(first != null, "first host works")
	print("EXPECTING ERRORS")
	check(Transport.direct_host(28900) == null, "second host on the same port fails")
	first.close()


## Stands in for the Steam program, which tests can't start or stop.
class FakeSteam extends RefCounted:
	var _status: int

	func _init(status: int) -> void:
		_status = status

	func steamInitEx(app_id: int, embed_callbacks: bool) -> Dictionary:
		assert(app_id == 480 and embed_callbacks)
		return {"status": _status, "verbal": "because"}

	func getSteamID() -> int:
		return 76561190000000001
