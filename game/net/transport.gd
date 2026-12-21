class_name Transport
extends RefCounted
## Opens connections. The rest of the game only sees a MultiplayerPeer, whatever carries it.

## More than the player limit, so an extra player can connect and be told the game is full.
const MAX_CONNECTIONS: int = 32


static func direct_host(port: int) -> MultiplayerPeer:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	return peer if peer.create_server(port, MAX_CONNECTIONS) == OK else null


static func direct_client(address: String, port: int) -> MultiplayerPeer:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	return peer if peer.create_client(address, port) == OK else null



## ENet answers slow replies by dropping most messages sent without a guarantee, for over 5 seconds.
## One stutter is enough, and someone who is just joining would never get the time or a ship.
## We send little, so it never has to: this lets it send more again, but never less.
static func drop_nothing(peer: MultiplayerPeer, id: int) -> void:
	if peer is ENetMultiplayerPeer:
		(peer as ENetMultiplayerPeer).get_peer(id).throttle_configure(5000, ENetPacketPeer.PACKET_THROTTLE_SCALE, 0)


# --- Steam ---
# Uses Steam's public test app, because a game's own app ID costs money.
# Friends see each other as playing "Spacewar". The host shares their Steam ID; no lobbies are used.
# The add-on is looked up while running, so the game still works without it.

const STEAM_TEST_APP: int = 480
const STEAM_NOT_RUNNING: int = 2

## The Steam add-on, or null when this copy was built without it.
static var steam: Object = find_steam()
static var _steam_ready: bool = false


static func find_steam() -> Object:
	_steam_ready = false
	return Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null


## Connects to the Steam program. Returns "" when ready, or a message for the player.
static func steam_start() -> String:
	if steam == null:
		return "This copy of the game was built without Steam. Join by address instead."
	if _steam_ready:
		return ""
	var result: Dictionary = steam.call("steamInitEx", STEAM_TEST_APP, true)
	if result["status"] == STEAM_NOT_RUNNING:
		return "Steam isn't running. Start Steam, or join by address."
	if result["status"] != 0:
		return "Steam didn't start: %s" % result["verbal"]
	_steam_ready = true
	return ""


static func steam_id() -> int:
	return steam.call("getSteamID") if _steam_ready else 0


static func steam_host() -> MultiplayerPeer:
	return _steam_peer("create_host", [0])


static func steam_client(host_id: int) -> MultiplayerPeer:
	return _steam_peer("create_client", [host_id, 0])


static func _steam_peer(method: String, arguments: Array) -> MultiplayerPeer:
	if not _steam_ready:
		return null
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	return peer if peer.callv(method, arguments) == OK else null
