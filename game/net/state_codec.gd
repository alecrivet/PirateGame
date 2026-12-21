class_name StateCodec
extends RefCounted
## Packs player and ship states into small messages. Anything damaged unpacks to null.

const PLAYER_BYTES: int = 31
const SHIP_BYTES: int = 32
const NO_SHIP: int = 255


static func pack(players: Array[PlayerState], ships: Array[ShipState]) -> PackedByteArray:
	var out: StreamPeerBuffer = StreamPeerBuffer.new()
	out.put_u8(players.size())
	out.put_u8(ships.size())
	for player: PlayerState in players:
		out.put_u32(player.id)
		out.put_double(player.time)
		out.put_u8(player.mode)
		out.put_u8(NO_SHIP if player.ship_id < 0 else player.ship_id)
		out.put_float(player.position.x)
		out.put_float(player.position.y)
		out.put_float(player.position.z)
		out.put_u16(roundi(wrapf(player.yaw, 0.0, TAU) / TAU * 65535.0))
		out.put_u16(roundi(clampf(player.speed, 0.0, 600.0) * 100.0))
		out.put_u8(int(player.airborne))
	for ship: ShipState in ships:
		out.put_u8(ship.id)
		out.put_double(ship.time)
		out.put_float(ship.position.x)
		out.put_float(ship.position.y)
		out.put_float(ship.heading)
		out.put_float(ship.speed)
		out.put_8(roundi(clampf(ship.rudder, -1.0, 1.0) * 127.0))
		out.put_u8(roundi(clampf(ship.sail, 0.0, 1.0) * 255.0))
		out.put_u8(int(ship.anchored) | int(ship.aground) << 1)
		out.put_u32(ship.wheel_holder)
	return out.data_array


static func unpack(bytes: PackedByteArray) -> WorldState:
	if bytes.size() < 2 or bytes.size() != 2 + bytes[0] * PLAYER_BYTES + bytes[1] * SHIP_BYTES:
		return null
	var data: StreamPeerBuffer = StreamPeerBuffer.new()
	data.data_array = bytes
	var player_count: int = data.get_u8()
	var ship_count: int = data.get_u8()
	var world: WorldState = WorldState.new()
	for i: int in player_count:
		var player: PlayerState = PlayerState.new()
		player.id = data.get_u32()
		player.time = data.get_double()
		var mode: int = data.get_u8()
		if mode >= PlayerMotor.Mode.size():
			return null
		player.mode = mode as PlayerMotor.Mode
		var ship_id: int = data.get_u8()
		player.ship_id = -1 if ship_id == NO_SHIP else ship_id
		player.position = Vector3(data.get_float(), data.get_float(), data.get_float())
		player.yaw = data.get_u16() / 65535.0 * TAU
		player.speed = data.get_u16() / 100.0
		player.airborne = data.get_u8() != 0
		if not player.position.is_finite() or not is_finite(player.time):
			return null
		world.players.append(player)
	for i: int in ship_count:
		var ship: ShipState = ShipState.new()
		ship.id = data.get_u8()
		ship.time = data.get_double()
		ship.position = Vector2(data.get_float(), data.get_float())
		ship.heading = data.get_float()
		ship.speed = data.get_float()
		ship.rudder = data.get_8() / 127.0
		ship.sail = data.get_u8() / 255.0
		var flags: int = data.get_u8()
		ship.anchored = flags & 1 != 0
		ship.aground = flags & 2 != 0
		ship.wheel_holder = data.get_u32()
		if not ship.position.is_finite() or not is_finite(ship.time + ship.heading + ship.speed):
			return null
		world.ships.append(ship)
	return world
