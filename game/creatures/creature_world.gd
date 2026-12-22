class_name CreatureWorld
extends Node3D
## The creatures of the sea. The seed puts each one somewhere. The host decides when they leap and whom they hit,
## and tells everyone. Where they are in between, every PC works out alone.

## The host decides this often what those around each player do. Players take turns, to spread the work.
const THINK_SECONDS: float = 0.15
## They're drawn this near the player, and looked for this often.
const SIGHT: float = 100.0
const LOOK_SECONDS: float = 0.5

var game: Game
## Every creature that has ever leapt, by key. All others are still where the seed put them.
var moved: Dictionary[StringName, Creature] = {}

## The nodes of those near this PC's player.
var _shown: Dictionary[StringName, CreatureVisual] = {}
var _next_look: float = 0.0
# Only the host uses these.
## Those in the air or about to be, and whom each has already hit.
var _leaping: Dictionary[Creature, Array] = {}
var _next_thought: float = 0.0
var _turn: int = 0
var _checked: float = 0.0


func _init(owner_game: Game) -> void:
	name = "Creatures"
	game = owner_game
	for biome: SeaBiome in game.ground.sea.biomes():
		var issue: String = CreatureCatalog.check_homes(biome, CreatureCatalog.kinds())
		if issue != "":
			CreatureCatalog.stop(issue)
	game.net.left.connect(_on_left)
	game.net.player_added.connect(_on_player_added)
	game.drawn.connect(_draw_near)
	game.pointing.sources.append(sights)


## The ones this player can see, to point at.
func sights(_from: Vector3, _way: Vector3) -> Array[Sight]:
	var found: Array[Sight] = []
	for visual: CreatureVisual in _shown.values():
		var creature: Creature = visual.creature
		found.append(Sight.new(creature.spot.rule.title, creature.place(game.clock.render_time()), creature.kind.size / 2.0))
	return found


## Everything within this distance of a place.
func near(at: Vector2, reach: float) -> Dictionary[StringName, Creature]:
	var found: Dictionary[StringName, Creature] = {}
	for biome: SeaBiome in game.ground.sea.biomes():
		for rule: SeaRule in biome.creatures:
			for spot: SeaSpot in game.ground.sea.spots_near(rule, at, reach):
				var key: StringName = spot.key()
				if not moved.has(key):
					found[key] = Creature.new(spot, CreatureCatalog.kinds()[rule.kind])
	for key: StringName in moved:
		if moved[key].to.distance_to(at) <= reach:
			found[key] = moved[key]
	return found


# --- Deciding, on the host ---

func _physics_process(_delta: float) -> void:
	if not game.net.is_host():
		return
	if not game.net.features.on(&"creatures"):
		# Or one that left before this would hit people once they are back.
		_leaping.clear()
		return
	var time: float = game.clock.now()
	var people: Array[PlayerState] = _people()
	_hit(people, time)
	_checked = time
	if time >= _next_thought and not people.is_empty():
		_next_thought = time + THINK_SECONDS / people.size()
		_turn = (_turn + 1) % people.size()
		_think(people, time)


## Decides for everything around whoever's turn it is.
func _think(people: Array[PlayerState], time: float) -> void:
	var ships: Dictionary[int, Course] = {}
	for ship: Ship in game.ships.values():
		ships[ship.state.id] = Course.of_ship(ship.state, ship.heading_rate(), ship.layout)
	var courses: Array[Course] = []
	courses.assign(ships.values())
	var prey: Array[Prey] = []
	for state: PlayerState in people:
		prey.append(Prey.new(state, ships[state.ship_id] if state.ship_id >= 0 else Course.of_player(state)))
	var around: Dictionary[StringName, Creature] = near(prey[_turn].place_in(0.0), _farthest_notice())
	for key: StringName in around:
		var creature: Creature = around[key]
		var to: Vector2 = CreatureRules.landing(creature, prey, courses, time, _is_open.bind(creature.spot.rule))
		if to.is_finite():
			_leap.rpc(key, creature.to, to, time + creature.kind.wind_up)
			_leaping[moved[key]] = []


func _farthest_notice() -> float:
	return CreatureCatalog.kinds().values().map(func(kind: CreatureKind) -> float: return kind.notice).max()


## Whether one can live here: in its own biome, with deep water all around.
func _is_open(at: Vector2, rule: SeaRule) -> bool:
	if game.ground.sea.amount(rule.biome, at) <= 0.0 or game.ground.is_blocked(at, rule.depth):
		return false
	for i: int in SeaBiomes.AROUND:
		if game.ground.is_blocked(at + Vector2.from_angle(TAU * i / SeaBiomes.AROUND) * rule.room, rule.depth):
			return false
	return true


func _hit(people: Array[PlayerState], time: float) -> void:
	for creature: Creature in _leaping.keys():
		for state: PlayerState in people:
			var feet: Vector3 = game.ships[state.ship_id].pose() * state.position if state.ship_id >= 0 else state.position
			if not state.id in _leaping[creature] and CreatureRules.touches(creature, _checked, time, feet):
				_leaping[creature].append(state.id)
				if state.ship_id >= 0 and game.ships[state.ship_id].state.wheel_holder == state.id:
					game.controls[state.ship_id].use(state.id, &"wheel")
				_shove.rpc_id(state.id, CreatureRules.push(creature))
				game.conditions.pour(ConditionWorld.player(state.id), &"on", creature.kind.leaves)
		if creature.flown(time) == 1.0:
			_leaping.erase(creature)


## Everyone who has arrived, as the host last heard.
func _people() -> Array[PlayerState]:
	var found: Array[PlayerState] = []
	if game.player != null:
		found.append(game.player.current_state(0.0))
	for remote: RemotePlayer in game.remotes.values():
		# Their message may name a ship that doesn't exist.
		if remote.latest != null and (remote.latest.ship_id < 0 or game.ships.has(remote.latest.ship_id)):
			found.append(remote.latest)
	return found


# --- Telling everyone ---

## Sent well before the leap starts, so every PC shows all of it.
@rpc("authority", "call_local", "reliable")
func _leap(key: StringName, from: Vector2, to: Vector2, start: float) -> void:
	if not moved.has(key):
		var creature: Creature = _find(key)
		if creature == null:
			return
		moved[key] = creature
		if _shown.has(key):
			_shown[key].creature = creature
	moved[key].leap(from, to, start)


## Each PC moves its own player, so it's told instead of moved.
@rpc("authority", "call_local", "reliable")
func _shove(push: Vector3) -> void:
	if game.player != null:
		game.player.shove(push)


## The creature with this key, where the seed put it, or null.
func _find(key: StringName) -> Creature:
	for biome: SeaBiome in game.ground.sea.biomes():
		for rule: SeaRule in biome.creatures:
			var square: PackedStringArray = key.trim_prefix("%s/%s/" % [rule.biome, rule.kind]).split(",")
			if square.size() == 2:
				var spot: SeaSpot = game.ground.sea.spot_in(rule, Vector2i(square[0].to_int(), square[1].to_int()))
				if spot != null and spot.key() == key:
					return Creature.new(spot, CreatureCatalog.kinds()[rule.kind])
	return null


## The rest a newcomer can work out from the seed.
func _on_player_added(id: int) -> void:
	if game.net.is_host() and id != 1:
		for key: StringName in moved:
			_leap.rpc_id(id, key, moved[key].from, moved[key].to, moved[key].start)


func _on_left(_reason: String) -> void:
	moved.clear()
	_leaping.clear()
	_show({})
	_next_look = 0.0
	_next_thought = 0.0


# --- Drawing ---

func _draw_near() -> void:
	if game.player == null:
		return
	if not game.net.features.on(&"creatures"):
		_show({})
		return
	var time: float = game.clock.render_time()
	if time >= _next_look:
		_next_look = time + LOOK_SECONDS
		var at: Vector3 = game.player.motor.world_position()
		_show(near(Vector2(at.x, at.z), SIGHT))
	for visual: CreatureVisual in _shown.values():
		visual.draw(time)


## Makes nodes for exactly these.
func _show(wanted: Dictionary[StringName, Creature]) -> void:
	for key: StringName in _shown.keys():
		if not wanted.has(key):
			_shown[key].queue_free()
			_shown.erase(key)
	for key: StringName in wanted:
		if not _shown.has(key):
			_shown[key] = CreatureVisual.new(wanted[key])
			add_child(_shown[key])
