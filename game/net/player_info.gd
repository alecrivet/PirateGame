class_name PlayerInfo
extends RefCounted
## One player on the roster.

var id: int = 0
var name: String = ""
## Picks the coat color; different for everyone in a game.
var color_index: int = 0


func to_data() -> Dictionary:
	return {"id": id, "name": name, "color": color_index}


static func from_data(data: Dictionary) -> PlayerInfo:
	var info: PlayerInfo = PlayerInfo.new()
	info.id = data["id"]
	info.name = data["name"]
	info.color_index = data["color"]
	return info
