class_name World
extends Ground
## The real islands: made from a seed, drawn and solid around whoever needs them.

var terrain: TerrainData
var streamer: ChunkStreamer
## Also keep land loaded here, for a camera that is away from every player.
var watched: Array[Vector3] = []


func _init(world_seed: int = int(Tuning.number("world.seed"))) -> void:
	terrain = TerrainData.new(IslandGenerator.new(world_seed))
	streamer = ChunkStreamer.new(terrain)
	add_child(streamer)
	var dock: Vector3 = dock_transform().origin
	sea = SeaBiomes.new(world_seed, Vector2(dock.x, dock.z), _was_land, SeaBiomeCatalog.biomes())


func _ready() -> void:
	add_dock()
	# Everyone starts here, so begin before anyone has joined.
	set_anchors([dock_spawn().origin])


func dock_transform() -> Transform3D:
	return terrain.generator.dock_transform()


func is_land(point: Vector2, draft: float) -> bool:
	return terrain.height(floori(point.x), floori(point.y)) > -draft


## The same, but as the seed made it, whatever players have dug or built since.
func _was_land(point: Vector2, draft: float) -> bool:
	return terrain.generator.height(floori(point.x), floori(point.y)) > -draft


func set_anchors(positions: Array[Vector3]) -> void:
	streamer.set_anchors(positions + watched)


func is_ready_at(place: Vector3) -> bool:
	return streamer.is_ready_at(place)
