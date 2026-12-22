class_name DigWorld
extends Node
## Digging and piling up land together. Anyone may ask, but only the host decides, then tells everyone.
## All changed land is in TerrainData, so whoever joins late gets it from there.

## A block came or went, dug or piled up by this player.
signal changed(plan: DigRules.Plan, player_id: int)
## The host answered this PC's last request. The reason is empty if it was done, or came too late to matter.
signal answered(reason: String)

## The host is a little behind on where people are.
const LEEWAY: float = 1.5
## Requests may arrive this many seconds early, because some messages travel faster than others.
const EARLY: float = 0.15
## A hull this close to a column's middle is over it.
const HULL_ROOM: float = 0.8
## Deeper inside a changed column than this, someone is buried.
const BURIED: float = 0.05

var game: Game
## Null on land without columns, such as FlatGround. Then nothing can be dug.
var terrain: TerrainData = null
var rules: DigRules = null

## On the host: when each player's shovel is ready again.
var _ready_at: Dictionary[int, float] = {}


func _init(owner_game: Game) -> void:
	name = "Digging"
	game = owner_game
	var issue: String = DigRules.problem_with(ItemCatalog.kinds().values())
	if issue != "":
		CatalogFile.stop("Digging", issue)
	var world: World = game.ground as World
	if world != null:
		terrain = world.terrain
		rules = DigRules.new(terrain, world.dock_transform())
	game.net.player_added.connect(_on_player_added)
	game.net.player_removed.connect(func(id: int) -> void: _ready_at.erase(id))
	game.net.left.connect(_on_left)
	add_child(DigEffects.new(self))


## Whether anything can be dug here now. Land that was already changed is there either way.
func is_on() -> bool:
	return rules != null and game.net.features.on(&"digging")


## Whether an item digs in this game. While it's in hand, both mouse buttons belong to digging.
func digs(item: StringName) -> bool:
	return is_on() and item != &"" and ItemCatalog.kind(item).dig_seconds > 0.0


## Seconds between two blocks with what a player holds, or 0 if it can't dig.
func seconds_for(player_id: int) -> float:
	var held: ItemKind = ItemCatalog.kind(game.hands.held_by(player_id))
	return held.dig_seconds / Tuning.number("dig.speed") if held != null else 0.0


## What this PC's player would do to a column. Don't ask for LEVEL: DigRules.toward() turns it into one of the others.
func plan(action: DigRules.Action, column: Vector2i) -> DigRules.Plan:
	var feet: Vector3 = game.player.motor.world_position()
	var made: DigRules.Plan = rules.plan(action, column, feet, game.items.pack())
	if made.refusal == "" and made.adds() and DigRules.would_bury(feet, made.block()):
		made.refusal = "You're standing there. Jump!"
	_check_way(made, game.player.id)
	return made


## Asks the host. The height is what the player saw, so a late request can't dig a second block.
func ask(wanted: DigRules.Plan) -> void:
	_dig.rpc_id(1, wanted.column, wanted.before, wanted.adds())


# --- Deciding, on the host ---

@rpc("any_peer", "call_local", "reliable")
func _dig(column: Vector2i, seen: int, adds: bool) -> void:
	var asker: int = multiplayer.get_remote_sender_id()
	if game.net.is_host():
		_answer.rpc_id(asker, _decide(asker, column, seen, adds))


## Returns why not, or "".
func _decide(asker: int, column: Vector2i, seen: int, adds: bool) -> String:
	var state: PlayerState = game.state_of(asker)
	var pack: Storage = game.items.pack_of(asker)
	var seconds: float = seconds_for(asker)
	var time: float = game.clock.now()
	if not is_on() or state == null or game.guns._is_busy(state) or pack == null or seconds == 0.0 or time < _ready_at.get(asker, 0.0) - EARLY:
		return ""
	if terrain.height(column.x, column.y) != seen:
		return ""
	var action: DigRules.Action = DigRules.Action.RAISE if adds else DigRules.Action.DIG
	var made: DigRules.Plan = rules.plan(action, column, game.world_place(state), pack, LEEWAY)
	_check_way(made, asker)
	if made.refusal != "":
		return made.refusal
	_ready_at[asker] = maxf(time, _ready_at.get(asker, 0.0)) + seconds
	if adds:
		var slot: int = pack.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.kind == made.item)
		if game.items.take_one(asker, slot, made.item) == null:
			return ""
	_change.rpc(column, made.after, made.surface, made.item, asker)
	if not adds:
		var dug: ItemStack = ItemStack.new(made.item, 1)
		if not game.items.give(asker, dug):
			game.items._put_down(dug, state)
	# Last, because what was just put down may lie on this very block.
	game.items.settle(column, made.before, made.after)
	return ""


## A new block may not land on another player or in a ship. Whoever asks looks after themselves: only
## their own PC knows how high they've jumped.
func _check_way(made: DigRules.Plan, asker: int) -> void:
	if made.refusal != "" or not made.adds():
		return
	for id: int in game.net.players:
		var state: PlayerState = game.state_of(id) if id != asker else null
		if state != null and DigRules.would_bury(game.world_place(state), made.block()):
			made.refusal = "Someone is standing there"
			return
	var top: Vector3 = Vector3(made.column.x + 0.5, made.after, made.column.y + 0.5)
	for ship: Ship in game.ships.values():
		var local: Vector3 = ship.pose().affine_inverse() * top
		if local.y > -ship.layout.draft and ship.outside_distance(local) < HULL_ROOM:
			made.refusal = "The ship is in the way"
			return


# --- Telling everyone ---

@rpc("authority", "call_local", "reliable")
func _change(column: Vector2i, after: int, surface: int, item: StringName, player_id: int) -> void:
	if terrain == null:
		return
	var made: DigRules.Plan = DigRules.Plan.new()
	made.column = column
	made.before = terrain.height(column.x, column.y)
	made.after = after
	made.surface = surface
	made.material = surface if made.adds() else terrain.surface(column.x, column.y)
	made.item = item
	terrain.set_column(column.x, column.y, after, surface)
	changed.emit(made, player_id)


@rpc("authority", "call_local", "reliable")
func _answer(reason: String) -> void:
	answered.emit(reason)


@rpc("authority", "call_remote", "reliable")
func _receive_land(bytes: PackedByteArray) -> void:
	if terrain != null:
		terrain.load_changes(LandCodec.unpack(bytes))


func _on_player_added(id: int) -> void:
	if game.net.is_host() and id != 1 and terrain != null:
		_receive_land.rpc_id(id, LandCodec.pack(terrain.changes()))


## The next game starts with untouched land, as it does with untouched holds.
func _on_left(_reason: String) -> void:
	_ready_at.clear()
	if terrain != null:
		terrain.load_changes({})


# --- Never inside the land ---

## Two people can act at the same moment, so a block may still land on someone. It lifts them.
func _physics_process(_delta: float) -> void:
	if terrain == null or game.player == null or game.player.motor.ship != null:
		return
	var motor: PlayerMotor = game.player.motor
	var column: Vector2i = Vector2i(floori(motor.position.x), floori(motor.position.z))
	if terrain.is_changed(column.x, column.y) and motor.position.y < terrain.height(column.x, column.y) - BURIED:
		motor.position.y = terrain.height(column.x, column.y)
		motor.velocity.y = maxf(motor.velocity.y, 0.0)
