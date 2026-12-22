class_name Markers
extends Node
## Every marker this PC shows. They're only a way of showing things, so nothing here is sent.

var all: Dictionary[StringName, Marker] = {}


func _init(game: Game) -> void:
	name = "Markers"
	# They hold on to ships, which go away with the game.
	game.net.left.connect(func(_reason: String) -> void: all.clear())


## The same id replaces the old one.
func put(id: StringName, marker: Marker) -> void:
	all[id] = marker


func remove(id: StringName) -> void:
	all.erase(id)


func _physics_process(delta: float) -> void:
	for id: StringName in all.keys():
		all[id].age += delta
		all[id].left -= delta
		if all[id].left <= 0.0:
			all.erase(id)
