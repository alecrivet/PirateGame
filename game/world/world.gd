class_name World
extends Ground
## The real islands and what stands in the sea: made from a seed, drawn and solid around whoever needs them.

var terrain: TerrainData
var streamer: ChunkStreamer
var island_props: IslandProps
## Islands too far away for blocks.
var far: FarIslands
var props: SeaProps
var prop_streamer: SeaPropStreamer
## Also keep land loaded here, for a camera that is away from every player.
var watched: Array[Vector3] = []


func _init(world_seed: int = int(Tuning.number("world.seed"))) -> void:
	terrain = TerrainData.new(IslandGenerator.new(world_seed))
	streamer = ChunkStreamer.new(terrain)
	add_child(streamer)
	island_props = IslandProps.new(streamer)
	add_child(island_props)
	far = FarIslands.new(terrain.generator, streamer)
	add_child(far)
	var dock: Vector3 = dock_transform().origin
	sea = SeaBiomes.new(world_seed, Vector2(dock.x, dock.z), _was_land, SeaBiomeCatalog.biomes())
	props = SeaProps.new(sea)
	prop_streamer = SeaPropStreamer.new(props)
	add_child(prop_streamer)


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


## Counts what stands in the sea too.
func is_blocked(point: Vector2, draft: float) -> bool:
	return props.is_blocked(point, draft) or super(point, draft)


## Follows the line until it meets land or something in the sea, however far off and whether or not it's loaded.
func sights(from: Vector3, way: Vector3) -> Array[Sight]:
	var found: Array[Sight] = super(from, way)
	var slack: float = deg_to_rad(Tuning.number("pointing.slack_degrees")) * 0.9
	var along: float = 1.0
	while along < Tuning.number("pointing.reach"):
		var at: Vector3 = from + way * along
		var flat: Vector2 = Vector2(at.x, at.z)
		# Lower than any of it could be: this is the sea in front of whatever comes next.
		if at.y < -slack * along:
			break
		if along < SeaPropStreamer.FADES_FROM:
			for prop: SeaProp in props.in_tile(SeaProps.tile_at(flat)):
				if maxf(prop.top_at(flat), 0.0) >= at.y - slack * along and prop.top_at(flat) > 0.0:
					found.append(Sight.new(prop.title, Vector3(at.x, clampf(at.y, 0.0, prop.top_at(flat)), at.z)))
					return found
		var island: Island = terrain.generator.map.at(flat)
		if island != null:
			var top: float = terrain.height(floori(at.x), floori(at.z))
			if top > 0.0 and top >= at.y - slack * along:
				found.append(Sight.new(island.title, Vector3(at.x, clampf(at.y, 0.0, top), at.z)))
				return found
		# Far away, a finer step couldn't be seen.
		along += maxf(1.0, along * 0.01)
	return found


func name_at(place: Vector3) -> String:
	var title: String = super(place)
	var at: Vector2 = Vector2(place.x, place.z)
	if title != "":
		return title
	var island: Island = terrain.generator.map.at(at)
	if island != null and is_land(at, 0.0):
		return island.title
	for biome: SeaBiome in sea.biomes():
		if sea.amount(biome.id, at) >= 0.5:
			return biome.title
	return ""


func set_anchors(positions: Array[Vector3]) -> void:
	island_props.set_people(positions)
	streamer.set_anchors(positions + watched)
	prop_streamer.set_anchors(positions + watched)


func show_island_props(wanted: bool) -> void:
	island_props.set_wanted(wanted)


func is_ready_at(place: Vector3) -> bool:
	return streamer.is_ready_at(place) and prop_streamer.is_ready_at(place)
