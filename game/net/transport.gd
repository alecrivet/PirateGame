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
