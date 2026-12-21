class_name LandCodec
extends RefCounted
## Packs every changed column into one message. Columns are grouped by chunk, so they take little
## room and can be anywhere in an endless sea.

## Far more than anyone could dig. A broken message can't use up the memory.
const MOST_BYTES: int = 1 << 26
const HEADER: int = 10
const EACH: int = 5


static func pack(changes: Dictionary[Vector2i, Vector2i]) -> PackedByteArray:
	var chunks: Dictionary[Vector2i, Array] = {}
	for column: Vector2i in changes:
		chunks.get_or_add(TerrainData.chunk_at(column.x, column.y), []).append(column)
	var raw: StreamPeerBuffer = StreamPeerBuffer.new()
	for chunk: Vector2i in chunks:
		raw.put_32(chunk.x)
		raw.put_32(chunk.y)
		raw.put_u16(chunks[chunk].size())
		for column: Vector2i in chunks[chunk]:
			var inside: Vector2i = column - chunk * TerrainData.CHUNK
			raw.put_u16(inside.y * TerrainData.CHUNK + inside.x)
			raw.put_16(changes[column].x)
			raw.put_u8(changes[column].y)
	var bytes: PackedByteArray = []
	bytes.resize(4)
	bytes.encode_u32(0, raw.data_array.size())
	if raw.data_array.size() > 0:
		bytes.append_array(raw.data_array.compress(FileAccess.COMPRESSION_DEFLATE))
	return bytes


## Whatever can be read. Anything that isn't a message from pack() gives nothing.
static func unpack(bytes: PackedByteArray) -> Dictionary[Vector2i, Vector2i]:
	var changes: Dictionary[Vector2i, Vector2i] = {}
	if bytes.size() <= 4 or bytes.decode_u32(0) > MOST_BYTES:
		return changes
	var raw: StreamPeerBuffer = StreamPeerBuffer.new()
	raw.data_array = bytes.slice(4).decompress(bytes.decode_u32(0), FileAccess.COMPRESSION_DEFLATE)
	while raw.get_available_bytes() >= HEADER:
		var chunk: Vector2i = Vector2i(raw.get_32(), raw.get_32())
		for i: int in raw.get_u16():
			if raw.get_available_bytes() < EACH:
				return changes
			var inside: int = raw.get_u16()
			var column: Vector2i = chunk * TerrainData.CHUNK + Vector2i(inside % TerrainData.CHUNK, floori(inside / float(TerrainData.CHUNK)))
			changes[column] = Vector2i(raw.get_16(), raw.get_u8())
	return changes
