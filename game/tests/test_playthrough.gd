extends NetTestCase
## Plays the real game from its menu, with key presses and mouse events, the way a person would.
## Nothing here reaches into the rules: it looks at what happened, then presses the next key.

const REAL_TIME := true
const SHARDS := 8
const SHIP := Game.SLOOP
const PACK := ItemWorld.BACKPACK
## A player walks around things. Anything slower than this is stuck.
const PATIENCE: float = 12.0
## Less when being stuck is what we expect.
var _patience: float = PATIENCE

var main: Node
var game: Game
var screen: InventoryScreen


func _init() -> void:
	port = 30400 + 50 * int(Options.number("shard"))


func after_each() -> void:
	await _halt()
	_patience = PATIENCE
	MouseGrab.release()
	if main != null:
		game.net.leave()
		_branches.erase(main)
		get_tree().set_multiplayer(null, main.get_path())
		main.queue_free()
		main = null
	for branch: Node in _branches:
		branch.get_node("Game/Net").leave()
		get_tree().set_multiplayer(null, branch.get_path())
		branch.queue_free()
	_branches.clear()
	Tuning.reload()
	Options._values.erase("debug")
	Settings.use_file("")
	await wait(0.1)


# --- Doing things ---

func _open_game(world_seed: int = 1) -> void:
	Tuning.override("world.seed", world_seed)
	main = (load("res://main.tscn") as PackedScene).instantiate()
	_connect_branch(main)
	game = main.get("_game")
	screen = main.find_children("*", "CanvasLayer", false, false).filter(func(n: Node) -> bool: return n is InventoryScreen)[0]
	await wait(0.2)


## Clicks the button that says this, on whichever menu is up.
func _press(words: String) -> void:
	for button: Button in main.find_children("*", "Button", true, false):
		if button.text == words and button.is_visible_in_tree():
			await _click(_middle(button))
			return
	check(false, "no button says \"%s\"" % words)


func _reads(words: String) -> bool:
	return main.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.is_visible_in_tree() and l.text == words)


func _type(text: String) -> void:
	for letter: String in text:
		var event: InputEventKey = InputEventKey.new()
		event.unicode = letter.unicode_at(0)
		event.pressed = true
		get_viewport().push_input(event, true)
	await wait(0.1)


func _menu() -> MainMenu:
	return main.get("_menu")


func _pause() -> PauseMenu:
	return main.get("_pause")


## Starts hosting by clicking through the menu.
func _host() -> void:
	Options.text("port")
	Options._values["port"] = str(port)
	await _press("Host a game")
	await _press("Host by address")
	check(await until(func() -> bool: return game.player != null and not game.player.frozen, 10.0), "clicked Host, and standing in the game")
	await wait(0.3)


func _key(code: Key, down: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	# Not straight to the window: the game also asks which keys are down.
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(code: Key) -> void:
	_key(code, true)
	await wait(0.05)
	_key(code, false)
	await wait(0.25)


func _mouse(at: Vector2, button: MouseButton = MOUSE_BUTTON_NONE, down: bool = false, shift: bool = false) -> void:
	var event: InputEventMouse
	if button == MOUSE_BUTTON_NONE:
		event = InputEventMouseMotion.new()
		event.relative = Vector2(12, 12)
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	else:
		event = InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		event.shift_pressed = shift
	event.position = at
	event.global_position = at
	# Without a window, Godot doesn't pass the mouse on by itself.
	get_viewport().push_input(event, true)
	await get_tree().process_frame


func _click(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT, shift: bool = false) -> void:
	await _mouse(at)
	await _mouse(at, button, true, shift)
	await _mouse(at, button, false, shift)
	await wait(0.15)


func _drag(from: Vector2, to: Vector2) -> void:
	await _mouse(from)
	await _mouse(from, MOUSE_BUTTON_LEFT, true)
	for step: int in range(1, 6):
		await _mouse(from.lerp(to, step / 5.0), MOUSE_BUTTON_NONE, true)
	await _mouse(to, MOUSE_BUTTON_LEFT, false)
	await wait(0.15)


func _halt() -> void:
	for code: Key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE]:
		if Input.is_physical_key_pressed(code):
			_key(code, false)
	await wait(0.2)


## Holds down whichever of W, A, S and D lead there, seen from the camera, and jumps along if asked.
## The goal is in the same space as the player: the ship's when aboard, otherwise the world's.
func _walk(goal: Callable, arrived: Callable, hop: bool = false) -> bool:
	var left: float = _patience
	while left > 0.0 and not arrived.call():
		var away: Vector3 = goal.call() - _feet()
		var push: Vector2 = Vector2(away.x, away.z).normalized().rotated(game.player.camera.yaw)
		var wanted: Dictionary[Key, bool] = {
			KEY_D: push.x > 0.38, KEY_A: push.x < -0.38, KEY_S: push.y > 0.38, KEY_W: push.y < -0.38, KEY_SPACE: hop}
		for code: Key in wanted:
			if Input.is_physical_key_pressed(code) != wanted[code]:
				_key(code, wanted[code])
		await get_tree().process_frame
		left -= get_process_delta_time()
	var ok: bool = arrived.call()
	await _halt()
	return ok


func _walk_to(goal: Vector3, hop: bool = false) -> bool:
	return await _walk(func() -> Vector3: return goal, func() -> bool:
		return Vector2(goal.x - _feet().x, goal.z - _feet().z).length() < 0.5, hop)


## From the dock beside the ship, over the gap.
func _jump_aboard() -> void:
	var ship: Ship = game.ships[SHIP]
	var dock: Transform3D = game.ground.dock_transform()
	check(await _walk_to(dock * Vector3(-1.4, 0, (dock.affine_inverse() * ship.pose().origin).z)), "stands beside the ship")
	check(await _walk(func() -> Vector3: return ship.pose().origin if _ship() == null else Vector3.ZERO,
			func() -> bool: return _ship() != null and game.player.motor.is_on_floor(), true), "jumps aboard")


func _open_hold() -> void:
	check(await _walk_to(_point(&"hatch")), "walks to the hatch")
	equal(game.interaction.prompt, "Open the hold", "prompt")
	await _tap(KEY_E)
	check(screen.is_open and screen.open_hold == SHIP, "E opens the hold")


# --- Looking ---

func _ship() -> Ship:
	return game.player.motor.ship


func _feet() -> Vector3:
	return game.player.motor.deck_position() if _ship() != null else game.player.motor.world_position()


func _point(title: StringName) -> Vector3:
	return game.ships[SHIP].layout.points[title]


func _middle(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func _slot(where: int, kind: StringName) -> Vector2:
	for view: SlotView in screen._views:
		if view.where == where and view.stack != null and view.stack.kind == kind and view.is_visible_in_tree() and view.get_parent() != screen._hotbar:
			return _middle(view)
	check(false, "no %s to click on" % kind)
	return Vector2.ZERO


func _carried(kind: StringName) -> int:
	return game.items.pack().total(kind)


func _only_drop() -> DroppedItem:
	equal(game.items.drops.size(), 1, "one thing lying around")
	return game.items.drops.values()[0] if not game.items.drops.is_empty() else null


# --- The playthroughs ---

func test_chat_owns_the_keyboard_and_mouse_until_sent_or_cancelled() -> void:
	await _open_game()
	await _host()
	await _tap(KEY_ENTER)
	check(not MouseGrab.is_held() and _reads("Crew"), "Enter opens crew chat")
	if MouseGrab.is_held():
		return
	var stood: Vector3 = _feet()
	_key(KEY_W, true)
	var wheel: EmoteWheel = main.find_children("*", "CanvasLayer", false, false).filter(func(n: Node) -> bool: return n is EmoteWheel)[0]
	for code: Key in [KEY_B, KEY_V, KEY_E, KEY_2, KEY_G, KEY_F, KEY_I, KEY_TAB]:
		_key(code, true)
		check(not wheel.is_open and not game.pointing.looking, "no wheel or pointing while typing")
		_key(code, false)
	await _click(Vector2(640, 360), MOUSE_BUTTON_RIGHT)
	await _click(Vector2(640, 360))
	await _halt()
	check(_feet().distance_to(stood) < 0.05 and not MouseGrab.is_held(), "typing and clicks never steer")
	check(not screen.is_open and screen.chosen == 0 and _carried(&"coconut") == 2, "no hotkeys")
	await _type("café [b]Привет[/b]")
	await _tap(KEY_ENTER)
	check(_reads("Pirate: café [b]Привет[/b]") and MouseGrab.is_held(), "plain text, then back to play")
	check(_reads("café [b]Привет[/b]"), "speech bubble above the speaker")
	var enter: InputEventKey = InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.physical_keycode = KEY_ENTER
	enter.shift_pressed = true
	enter.pressed = true
	get_viewport().push_input(enter, true)
	await wait(0.1)
	check(_reads("Nearby"), "Shift+Enter opens nearby chat")
	await _type("/me waves")
	await _tap(KEY_ENTER)
	check(_reads("[Nearby] * Pirate waves"), "a nearby action names its speaker")
	await _tap(KEY_ENTER)
	await _type("belay that")
	await _tap(KEY_ESCAPE)
	check(not _reads("Pirate: belay that") and MouseGrab.is_held() and not _pause().visible, "Escape cancels first")
	await _tap(KEY_ESCAPE)
	check(_pause().visible, "next Escape pauses")


func test_chat_wraps_a_long_word_and_reopens_without_old_bubbles() -> void:
	await _open_game(7)
	await _host()
	var words: String = "W".repeat(int(Tuning.number("chat.max_length")))
	await _tap(KEY_ENTER)
	await _type(words + "too much")
	await _tap(KEY_ENTER)
	var view: ChatView = main.get("_chat")
	check(view._scroll.position.y > HealthView.CORNER.y + HealthView.BLOCK, "chat clears the health row")
	check(_reads("Pirate: " + words), "the editor limits the message to a full line")
	for label: Label in view.find_children("*", "Label", true, false):
		if words in label.text:
			check(label.size.x <= view._scroll.size.x and label.get_line_count() > 1, "long words wrap")
	Tuning.override("chat.visible_seconds", 0.1)
	Tuning.override("chat.bubble_seconds", 0.1)
	await wait(0.2)
	check(not _reads(words) and not _reads("Pirate: " + words), "speech fades")
	await _tap(KEY_ENTER)
	check(_reads("Pirate: " + words) and not _reads(words), "only the log comes back")
	game.net.leave()
	await wait(0.1)
	check(not view.typing() and not MouseGrab.is_held() and not _reads("Pirate: " + words), "leaving clears chat")


func test_backpack_keys_on_the_dock() -> void:
	await _open_game()
	await _host()
	check(MouseGrab.is_held(), "the mouse looks around")
	await _tap(KEY_TAB)
	check(screen.is_open and not MouseGrab.is_held(), "Tab opens the backpack and frees the mouse")
	var stood: Vector3 = _feet()
	_key(KEY_W, true)
	await wait(0.4)
	await _halt()
	check(_feet().distance_to(stood) < 0.05, "stands still while it's open")
	await _click(Vector2(60, 60))
	check(screen.is_open and not MouseGrab.is_held(), "a click beside it changes nothing")
	await _tap(KEY_ESCAPE)
	check(not screen.is_open and MouseGrab.is_held() and not _pause().visible, "Escape closes it, without opening the menu")
	await _tap(KEY_1)
	await _tap(KEY_G)
	equal([_carried(&"coconut"), game.items.drops.size()], [1, 1], "G drops one coconut")
	equal(game.interaction.prompt, "Pick up Coconut", "prompt")
	await _tap(KEY_E)
	equal([_carried(&"coconut"), game.items.drops.size()], [2, 0], "E picks it up")
	await _tap(KEY_ESCAPE)
	check(_pause().visible, "with nothing open, Escape brings up the menu")


## Every island has its own hills, so what works on one can fail on another.
func test_dropping_on_the_first_island() -> void:
	await _drop_inland(1)


func test_dropping_on_other_islands() -> void:
	for world_seed: int in [2, 7]:
		await _drop_inland(world_seed)
		await after_each()
		port += 1


func _drop_inland(world_seed: int) -> void:
	await _open_game(world_seed)
	await _host()
	check(await _walk_to(game.ground.dock_transform() * Vector3(0, 0, 14), true), "seed %d: gets inland" % world_seed)
	await wait(0.4)
	await _tap(KEY_2)
	await _tap(KEY_G)
	var rum: DroppedItem = _only_drop()
	if rum != null:
		var ground: int = (game.ground as World).terrain.height(floori(rum.position.x), floori(rum.position.z))
		near(rum.position.y, ground, 0.02, "seed %d: lies on the ground" % world_seed)
	await _tap(KEY_E)
	equal(_carried(&"rum"), 1, "seed %d: picked up again" % world_seed)


func test_sharing_the_hold_with_a_friend() -> void:
	await _open_game()
	await _host()
	var branch: Node = Node.new()
	_connect_branch(branch)
	var friend: Game = Game.new(World.new(1))
	friend.start_aboard = true
	branch.add_child(friend)
	friend.net.join(Transport.direct_client("127.0.0.1", port), "Anne")
	check(await until(func() -> bool: return friend.player != null and friend.items.hold(SHIP) != null, 8.0), "the friend is aboard")
	friend.player.read_input = func() -> MoveInput: return MoveInput.new()
	await _jump_aboard()
	await _open_hold()
	await _click(_slot(SHIP, &"hide"), MOUSE_BUTTON_LEFT, true)
	equal(_carried(&"hide"), 6, "shift+click takes the hides")
	await _drag(_slot(SHIP, &"club"), _middle(screen._hotbar.get_child(5)))
	check(game.items.pack().at(5) != null and game.items.pack().at(5).kind == &"club", "the club is on the hotbar")
	await _click(_slot(SHIP, &"driftwood"), MOUSE_BUTTON_RIGHT)
	equal(game.items.hold(SHIP).to_data().filter(func(e: Array) -> bool: return e[1] == "driftwood").size(), 3, "right-click splits a stack")
	friend.player.board(friend.ships[SHIP], _point(&"hatch") + Vector3(0.7, 0, 0.7))
	await wait(0.4)
	equal(friend.items.hold(SHIP).total(&"hide"), 0, "the friend sees the hides are gone")
	friend.items.send(PACK, 0, SHIP)
	await wait(0.4)
	check(_slot(SHIP, &"coconut") != Vector2.ZERO, "the friend's coconuts appear on the open screen")
	await _tap(KEY_E)
	check(not screen.is_open and MouseGrab.is_held(), "E closes it")


func test_sailing_and_swimming_with_cargo() -> void:
	await _open_game()
	await _host()
	await _jump_aboard()
	check(await _walk_to(Vector3(-1.2, 1.5, 0.3)), "walks to a clear spot")
	await _tap(KEY_2)
	await _tap(KEY_G)
	var rum: DroppedItem = _only_drop()
	var ship: Ship = game.ships[SHIP]
	for job: Array in [[&"anchor", "Raise the anchor"], [&"sail", "Set half sail"]]:
		check(await _walk_to(_point(job[0])), "walks to the %s" % job[0])
		equal(game.interaction.prompt, job[1], "prompt")
		await _tap(KEY_E)
	check(await until(func() -> bool: return ship.state.speed > 1.5, 8.0), "under way")
	# Between a physics step and the next picture, the ship has moved and the bottle hasn't been drawn yet.
	await game.drawn
	near((ship.pose().affine_inverse() * rum.position).distance_to(rum.spot), 0.0, 0.02, "the rum stays put on deck")
	check(await _walk(func() -> Vector3: return Vector3(-4.5, 0, 0) if _ship() != null else _feet() + ship.pose().basis * Vector3(-3, 0, 0),
			func() -> bool: return game.player.motor.mode == PlayerMotor.Mode.SWIM, true), "jumps overboard")
	await wait(0.8)
	await _tap(KEY_1)
	await _tap(KEY_G)
	equal(_carried(&"coconut"), 1, "drops a coconut in the sea")
	check(game.items.drops.values().any(func(d: DroppedItem) -> bool: return d.afloat), "it floats")
	await _tap(KEY_E)
	equal(_carried(&"coconut"), 2, "and can be fished out")


func test_smashing_a_bottle_aboard() -> void:
	await _open_game()
	await _host()
	await _jump_aboard()
	check(await _walk_to(Vector3(-1.2, 1.5, 0.3)), "walks to a clear spot")
	await _tap(KEY_2)
	game.player.camera.yaw = 0.0
	game.player.camera.pitch = -1.2
	await _click(Vector2(400, 300), MOUSE_BUTTON_RIGHT)
	await wait(0.5)
	equal([_carried(&"rum"), game.items.drops.size()], [0, 0], "thrown at the deck, it smashes")
	check(await until(func() -> bool: return not game.ships[SHIP].find_children("Stain*", "", false, false).is_empty(), 3.0), "the deck is soaked")


func test_taking_a_gun_from_the_debug_table() -> void:
	Options.text("port")
	Options._values["port"] = str(port)
	Options._values["debug"] = ""
	await _open_game()
	check(await until(func() -> bool: return game.player != null and not game.player.frozen, 10.0), "--debug starts the game by itself")
	await wait(0.3)
	var gun: Vector3 = DebugTable.place(ItemCatalog.kinds().keys().find(&"blunderbuss"))
	check(await _walk_to(game.ground.dock_transform() * (gun + Vector3(-0.9, 0, 0))), "walks from the dock onto the raft")
	equal(game.interaction.prompt, "Pick up Blunderbuss", "prompt")
	await _tap(KEY_E)
	equal(_carried(&"blunderbuss"), 1, "E takes it")
	check(await until(func() -> bool: return game.items.drops.size() == ItemCatalog.kinds().size(), 3.0), "another takes its place")


func test_throwing_a_coconut_with_the_mouse() -> void:
	await _open_game()
	await _host()
	await _tap(KEY_1)
	var had: int = _carried(&"coconut")
	await _click(Vector2(400, 300), MOUSE_BUTTON_RIGHT)
	equal([_carried(&"coconut"), game.throwing.flying.size()], [had - 1, 1], "a right click throws one")
	check(await until(func() -> bool: return game.items.drops.size() == 1, 4.0), "it comes down")
	var far: float = _only_drop().position.distance_to(game.player.motor.world_position())
	check(far > 4.0, "well away, not at the feet, but only %.1f m" % far)


func test_drinking_then_falling_in() -> void:
	await _open_game()
	await _host()
	var rum: int = game.items.pack().slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.kind == &"rum")
	await _tap(KEY_1 + rum as Key)
	await _tap(KEY_F)
	equal(game.items.pack().total(&"rum"), 0, "drank it")
	equal(_matters(), [&"drunk"], "and feels it")
	var dock: Transform3D = game.ground.dock_transform()
	check(await _walk(func() -> Vector3: return dock * Vector3(12, 0, -10),
			func() -> bool: return game.player.motor.mode == PlayerMotor.Mode.SWIM), "walks off the dock, however crookedly")
	check(await until(func() -> bool: return &"wet" in _matters(), 2.0), "wet")
	check(await until(func() -> bool: return _matters() == [&"wet"], 20.0), "and the cold sea sobers them up")


func test_firing_the_blunderbuss() -> void:
	await _open_game()
	await _host()
	await _jump_aboard()
	await _open_hold()
	await _click(_slot(SHIP, &"blunderbuss"), MOUSE_BUTTON_LEFT, true)
	await _tap(KEY_E)
	check(not screen.is_open, "the hold is closed")
	var shots: Array = [0]
	game.guns.fired.connect(func(_a: int, _b: GunKind, _c: Vector3, _d: Vector3) -> void: shots[0] += 1)
	await _click(Vector2(640, 360))
	equal(shots[0], 0, "a click does nothing with coconuts in hand")
	await _tap(KEY_1 + game.items.pack().slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.kind == &"blunderbuss") as Key)
	equal(screen._hint.text, "Click: fire Blunderbuss   Right-click: throw", "hint")
	var stood: Vector3 = _feet()
	await _click(Vector2(640, 360))
	await _click(Vector2(640, 360))
	equal(shots[0], 1, "it fires, then has to reload")
	await wait(0.5)
	check(_feet().distance_to(stood) > 1.0 or _ship() == null, "and kicks")
	check(await until(func() -> bool: return game.guns.loaded() >= 1.0, 4.0), "loaded again")
	await _tap(KEY_TAB)
	await _click(Vector2(60, 60))
	equal(shots[0], 1, "clicks in the backpack don't fire")


func test_pointing_and_emotes() -> void:
	await _open_game()
	await _host()
	var bell: Vector3 = game.ground.bell_position()
	check(await _walk_to(bell + game.ground.dock_transform().basis * Vector3(-1.0, 0, 3.5)), "walks along the dock")
	_key(KEY_V, true)
	await wait(0.6)
	check(not (main.find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n is PointView)[0] as PointView)._words.text.is_empty(), "V says what is there")
	equal(game.markers.all.size(), 0, "nothing yet")
	_key(KEY_V, false)
	await wait(0.3)
	equal(game.markers.all.size(), 1, "letting go points at it")
	var wheel: EmoteWheel = main.find_children("*", "CanvasLayer", false, false).filter(func(n: Node) -> bool: return n is EmoteWheel)[0]
	var yaw: float = game.player.camera.yaw
	_key(KEY_B, true)
	await wait(0.1)
	check(wheel.is_open, "B opens the wheel")
	for i: int in 6:
		await _mouse(Vector2(640, 360))
	var chosen: StringName = wheel.chosen()
	check(chosen != &"", "the mouse picks one")
	near(game.player.camera.yaw, yaw, 0.001, "and doesn't turn the camera")
	_key(KEY_B, false)
	await wait(0.2)
	check(not wheel.is_open, "letting go closes it")
	check(chosen in [game.emotes.staying(1), game.emotes.doing(1)], "and starts %s" % chosen)
	_key(KEY_W, true)
	await wait(0.4)
	await _halt()
	equal(game.emotes.staying(1), &"", "walking ends it")
	_key(KEY_B, true)
	await wait(0.1)
	_key(KEY_B, false)
	await wait(0.2)
	equal([game.emotes.staying(1), wheel.visible], [&"", false], "the middle does nothing")


func _matters() -> Array:
	return game.conditions.of(game.player.id).current()


## The palm nearest the dock's shore end.
func _palm_to_walk_to() -> Vector3:
	var world: World = game.ground as World
	var shore: Vector3 = world.dock_transform().origin
	var best: Vector3 = Vector3.INF
	for chunk: Vector2i in world.streamer.loaded_chunks():
		for spot: PropSpot in world.streamer.props_in(chunk):
			if spot.kind.begins_with("palm") and spot.transform.origin.distance_to(shore) < best.distance_to(shore):
				best = spot.transform.origin
	return best


func test_a_palm_is_in_the_way_unless_switched_off() -> void:
	await _open_game()
	await _host()
	check(await _walk_to(game.ground.dock_transform() * Vector3(0, 0, 3)), "walks off the dock")
	var palm: Vector3 = _palm_to_walk_to()
	var is_there: Callable = func() -> bool: return Vector2(palm.x - _feet().x, palm.z - _feet().z).length() < 0.5
	check(await _walk(func() -> Vector3: return palm, func() -> bool:
		return Vector2(palm.x - _feet().x, palm.z - _feet().z).length() < 1.0, true), "walks up to a palm")
	_patience = 2.0
	check(not await _walk(func() -> Vector3: return palm, is_there, true), "but not into it")
	game.rules.switch(&"props", false)
	await wait(0.1)
	check(await _walk(func() -> Vector3: return palm, is_there, true), "with palms switched off, nothing is there")
	# On a slow PC they slide on a little after letting go of the keys, so go by where they came to rest.
	await wait(0.5)
	var rested: Vector3 = _feet()
	game.rules.switch(&"props", true)
	await wait(0.5)
	near(_feet().distance_to(rested), 0.0, 0.05, "when it comes back, it leaves whoever stands there alone")
	var shore: Vector3 = game.ground.dock_transform() * Vector3(0, 0, 3)
	check(await _walk(func() -> Vector3: return shore, func() -> bool:
		return Vector2(palm.x - _feet().x, palm.z - _feet().z).length() > 1.5, true), "until they step out")
	check(not await _walk(func() -> Vector3: return palm, is_there, true), "then it's in the way again")


func test_pausing_settings_and_going_home() -> void:
	await _open_game()
	check(_menu().visible and not MouseGrab.is_held(), "starts on the main menu")
	await _host()
	check(not _menu().visible and MouseGrab.is_held(), "the menu makes way for the game")
	check(await _walk_to(game.ground.dock_transform() * Vector3(0, 0, -1)), "walks down the dock")
	await _tap(KEY_ESCAPE)
	check(_pause().visible and not MouseGrab.is_held(), "Escape pauses and frees the mouse")
	var stood: Vector3 = _feet()
	_key(KEY_W, true)
	await wait(0.4)
	await _halt()
	check(_feet().distance_to(stood) < 0.05, "stands still on the menu")
	await _click(Vector2(60, 60))
	check(_pause().visible and not MouseGrab.is_held(), "a click beside it changes nothing")
	await _press("Settings")
	var slider: HSlider = _pause().find_child("volume", true, false)
	await _click(slider.get_global_rect().position + Vector2(slider.size.x * 0.25, slider.size.y / 2.0))
	near(Settings.number(&"volume"), 0.25, 0.06, "the slider sets the volume")
	near(AudioServer.get_bus_volume_linear(0), Settings.number(&"volume"), 0.01, "and it's heard")
	await _tap(KEY_ESCAPE)
	check(_pause().visible, "Escape leaves the settings first")
	await _tap(KEY_ESCAPE)
	check(not _pause().visible and MouseGrab.is_held(), "and then the menu")
	await _tap(KEY_ESCAPE)
	await _press("Return to the dock")
	check(not _pause().visible and MouseGrab.is_held(), "back in the game")
	check(await until(func() -> bool: return _feet().distance_to(game.ground.dock_spawn().origin) < 0.5, 2.0), "where everyone starts")
	await _tap(KEY_ESCAPE)
	await _press("End the game for everyone")
	check(_menu().visible and _menu().page == MainMenu.HOME and not _pause().visible, "home again")
	check(game.player == null and not MouseGrab.is_held(), "the game is over")
	port += 1
	await _host()


func test_joining_from_the_menu() -> void:
	await _open_game()
	await _press("Aboard the sloop")
	await _press("Join a friend")
	await _press("Join")
	check(_reads("Enter the host's Steam ID or address."), "says what's missing")
	await _type("localhost:%d" % port)
	await _press("Join")
	equal(_menu().page, MainMenu.WAITING, "looking for the host")
	check(await until(func() -> bool: return _reads("Couldn't reach the host."), 10.0), "nobody is hosting yet")
	equal(_menu().page, MainMenu.JOIN, "ready to try again")
	await _press("Join")
	await _press("Cancel")
	check(_menu().page == MainMenu.JOIN and not game.net.is_active(), "Cancel stops looking")
	var branch: Node = Node.new()
	_connect_branch(branch)
	var friend: Game = Game.new(World.new(1))
	branch.add_child(friend)
	friend.net.host(Transport.direct_host(port), "Anne")
	check(await until(func() -> bool: return friend.player != null, 8.0), "a friend hosts")
	friend.player.read_input = func() -> MoveInput: return MoveInput.new()
	await _press("Join")
	check(await until(func() -> bool: return game.player != null, 8.0), "joined")
	check(_ship() != null and not _menu().visible, "aboard the sloop, as chosen")
	await _tap(KEY_ESCAPE)
	check(_reads("Crew: Anne, Pirate"), "the menu lists the crew")
	friend.net.leave()
	check(await until(func() -> bool: return _reads("The host closed the game."), 8.0), "says why it ended")
	check(_menu().page == MainMenu.HOME and not _pause().visible, "on the main menu")


func test_the_host_is_asked_twice_before_ending_it_for_friends() -> void:
	await _open_game()
	await _host()
	var branch: Node = Node.new()
	_connect_branch(branch)
	var friend: Game = Game.new(World.new(1))
	branch.add_child(friend)
	friend.net.join(Transport.direct_client("127.0.0.1", port), "Anne")
	check(await until(func() -> bool: return friend.player != null, 8.0), "a friend joins")
	await _tap(KEY_ESCAPE)
	await _press(PauseMenu.END)
	check(game.net.is_active() and _pause().visible, "still playing")
	await _press("Everyone gets sent home. Sure?")
	check(not game.net.is_active() and _menu().visible, "ended")


# --- Digging ---

## Turns the camera with the mouse until it faces this way.
func _look(yaw: float, pitch: float) -> void:
	var camera: CameraRig = game.player.camera
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.relative = Vector2(wrapf(camera.yaw - yaw, -PI, PI), camera.pitch - pitch) / (CameraRig.TURN * Settings.number(&"mouse_speed"))
	event.position = get_viewport().get_visible_rect().get_center()
	get_viewport().push_input(event, true)
	await wait(0.1)


func _press_mouse(button: MouseButton, seconds: float = 0.05) -> void:
	var middle: Vector2 = get_viewport().get_visible_rect().get_center()
	await _mouse(middle, button, true)
	await wait(seconds)
	await _mouse(middle, button, false)
	await wait(0.4)


## Looks up from their feet until the outline is on this column.
func _look_at_column(tool: Shovel, column: Vector2i, yaw: float) -> void:
	for pitch: float in [-1.4, -1.3, -1.2, -1.1, -1.0, -0.9, -0.8, -0.7, -0.6]:
		await _look(yaw, pitch)
		if _outlined(tool) == column:
			return
	check(false, "can't find %s with the outline" % column)


func _outlined(tool: Shovel) -> Vector2i:
	return Vector2i(floori(tool._outline.position.x), floori(tool._outline.position.z))


func _land() -> int:
	return _carried(&"sand") + _carried(&"dirt") + _carried(&"stone")


func _join_friend(title: String) -> Game:
	var branch: Node = Node.new()
	_connect_branch(branch)
	var friend: Game = Game.new(World.new(1))
	branch.add_child(friend)
	friend.net.join(Transport.direct_client("127.0.0.1", port), title)
	check(await until(func() -> bool: return friend.player != null and not friend.player.frozen and friend.items.pack() != null, 10.0), "%s is here" % title)
	friend.player.read_input = func() -> MoveInput: return MoveInput.new()
	return friend


## Two friends dig a moat, and a third, who joins late, falls into it.
func test_digging_a_moat() -> void:
	await _open_game()
	await _host()
	await _jump_aboard()
	await _open_hold()
	await _click(_slot(SHIP, &"shovel"), MOUSE_BUTTON_LEFT, true)
	equal(_carried(&"shovel"), 1, "takes a shovel from the hold")
	await _tap(KEY_E)
	var dock: Transform3D = game.ground.dock_transform()
	check(await _walk(func() -> Vector3: return Vector3(6, 0, 0) if _ship() != null else _feet(),
			func() -> bool: return _ship() == null and game.player.motor.is_on_floor(), true), "jumps back to the dock")
	check(await _walk_to(dock * Vector3(0, 0, -4), true), "along the dock")
	check(await _walk_to(dock * Vector3(0, 0, 12), true), "and inland")
	var land: TerrainData = (game.ground as World).terrain
	var tool: Shovel = main.find_child("Shovel", false, false)
	var inland: float = dock.basis.get_euler().y + PI
	await _look(inland, -0.9)
	await _press_mouse(MOUSE_BUTTON_LEFT)
	check(land.changes().is_empty() and not tool._outline.visible, "a click without a shovel in hand does nothing")
	await _tap((KEY_1 + game.items.pack().slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.kind == &"shovel")) as Key)
	check(tool._outline.visible, "with one, the block ahead is outlined")
	var ahead: Vector2i = _outlined(tool)
	var top: int = land.height(ahead.x, ahead.y)
	await _press_mouse(MOUSE_BUTTON_LEFT)
	equal([land.height(ahead.x, ahead.y), _land()], [top - 1, 1], "left click digs exactly that one")
	# Now they look over the hole, at the block behind it.
	await _look_at_column(tool, ahead, inland)
	await _press_mouse(MOUSE_BUTTON_RIGHT)
	equal([land.height(ahead.x, ahead.y), _land()], [top, 0], "right click puts it back")
	await _press_mouse(MOUSE_BUTTON_RIGHT)
	equal(tool._words.text, "Nothing to pile up. Dig some first", "and says why there can't be more")
	equal([_carried(&"shovel"), game.throwing.flying.size(), game.items.drops.size()], [1, 0, 0], "and never throws the shovel")
	check(not "throw" in screen._hint.text, "or offers to")
	# From here on, a moat of three columns, two deep, right in front of them.
	var across: Vector2i = Vector2i(0, 1) if absf(dock.basis.z.x) > absf(dock.basis.z.z) else Vector2i(1, 0)
	var moat: Array[Vector2i] = [ahead - across, ahead, ahead + across]
	var friend: Game = await _join_friend("Anne")
	var beside: Vector2i = ahead - across * 2
	friend.player.place(Transform3D(Basis.IDENTITY, Vector3(beside.x + 0.5, land.height(beside.x, beside.y) + 0.1, beside.y + 0.5)))
	game.items.give(friend.net.my_id(), ItemStack.new(&"shovel", 1))
	await wait(0.5)
	friend.hands.choose(friend.items.pack().slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.kind == &"shovel"))
	var bottom: int = land.height(ahead.x, ahead.y) - 2
	await _look_at_column(tool, ahead, inland)
	var middle: Vector2 = get_viewport().get_visible_rect().get_center()
	await _mouse(middle, MOUSE_BUTTON_LEFT, true)
	for i: int in 6:
		var column: Vector2i = moat[2 * (i % 2)]
		if friend.digging.terrain.height(column.x, column.y) > bottom:
			friend.digging.ask(friend.digging.plan(DigRules.Action.DIG, column))
		if land.height(ahead.x, ahead.y) <= bottom:
			await _mouse(middle, MOUSE_BUTTON_LEFT, false)
		await wait(0.35)
	await _mouse(middle, MOUSE_BUTTON_LEFT, false)
	await wait(0.4)
	for column: Vector2i in moat:
		check(land.height(column.x, column.y) <= bottom, "the moat is dug at %s" % column)
	equal(friend.digging.terrain.changes(), land.changes(), "both see the same moat")
	check(_land() >= 2, "holding the button keeps digging")
	var late: Game = await _join_friend("Mary")
	equal(late.digging.terrain.changes(), land.changes(), "so does Mary, who joins late")
	late.player.place(Transform3D(Basis.IDENTITY, _feet() + Vector3.UP * 0.1))
	late.player.read_input = func() -> MoveInput:
		var input: MoveInput = MoveInput.new()
		var away: Vector3 = Vector3(ahead.x + 0.5, 0, ahead.y + 0.5) - late.player.motor.position
		input.direction = Vector2(away.x, away.z).limit_length(1.0).rotated(late.player.camera.yaw)
		return input
	check(await until(func() -> bool: return late.player.motor.is_on_floor() and late.player.motor.position.y < bottom + 0.1, 5.0),
			"Mary falls into the moat, at %s" % late.player.motor.position)
	await _tap(KEY_C)
	check(tool._showing == DigRules.Action.LEVEL, "C levels")


func test_leveling_and_the_harbor() -> void:
	await _open_game()
	await _host()
	var dock: Transform3D = game.ground.dock_transform()
	var land: TerrainData = (game.ground as World).terrain
	var tool: Shovel = main.find_child("Shovel", false, false)
	game.items.give(1, ItemStack.new(&"shovel", 1))
	await _tap((KEY_1 + game.items.pack().slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.kind == &"shovel")) as Key)
	await _look(dock.basis.get_euler().y + PI, -0.9)
	check(await _walk_to(dock * Vector3(0, 0, 0)), "walks to the shore")
	equal(tool._words.text, "The dock needs this ground", "explains")
	await _press_mouse(MOUSE_BUTTON_LEFT)
	check(land.changes().is_empty(), "the shore stays")
	check(await _walk_to(dock * Vector3(0, 0, 18), true), "walks up the hill")
	await wait(0.5)
	var feet: int = roundi(_feet().y)
	var before: Dictionary[Vector2i, int] = {}
	_key(KEY_C, true)
	for turn: int in 12:
		await _look(dock.basis.get_euler().y + PI + turn * TAU / 12.0, -0.6)
		var column: Vector2i = _outlined(tool)
		if not before.has(column):
			before[column] = land.height(column.x, column.y)
		await wait(1.2)
		check(tool._words.text in ["Level with your feet", "Nothing to pile up. Dig some first"] or tool._words.text.begins_with("You need") or land.height(column.x, column.y) != before[column],
				"turn %d says \"%s\"" % [turn, tool._words.text])
	_key(KEY_C, false)
	var level: int = 0
	for column: Vector2i in before:
		check(absi(land.height(column.x, column.y) - feet) <= absi(before[column] - feet), "no further from level than before")
		level += int(land.height(column.x, column.y) == feet)
	check(level >= 6, "%d of %d around are level now" % [level, before.size()])
	var behind: float = dock.basis.get_euler().y
	await _look(behind, -1.0)
	var middle: Vector2 = get_viewport().get_visible_rect().get_center()
	await _mouse(middle, MOUSE_BUTTON_LEFT, true)
	await wait(0.5)
	game.rules.switch(&"digging", false)
	await wait(0.2)
	var dug: Dictionary[Vector2i, Vector2i] = land.changes()
	check(not dug.is_empty() and not tool._outline.visible and tool._words.text == "", "switched off in the middle: no outline and no words")
	await wait(0.6)
	equal(land.changes(), dug, "nothing more is dug, and nothing is put back")
	check(game.throwing.can_throw(), "now it's an ordinary thing that can be thrown")
	game.rules.switch(&"digging", true)
	await wait(0.6)
	equal(land.changes(), dug, "switched on, it waits for a new click")
	check(tool._outline.visible, "and the outline is back")
	await _mouse(middle, MOUSE_BUTTON_LEFT, false)
	await _press_mouse(MOUSE_BUTTON_LEFT)
	check(land.changes() != dug, "digs again")
	var shots: Array[StringName] = []
	game.guns.fired.connect(func(_shooter: int, kind: GunKind, _from: Vector3, _aim: Vector3) -> void: shots.append(kind.id))
	await _press_mouse(MOUSE_BUTTON_LEFT)
	equal(shots.size(), 0, "a shovel doesn't shoot")
	game.items.give(1, ItemStack.new(&"blunderbuss", 1))
	await _tap((KEY_1 + game.items.pack().slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.kind == &"blunderbuss")) as Key)
	dug = land.changes()
	await _press_mouse(MOUSE_BUTTON_LEFT)
	equal([shots, land.changes() == dug], [[&"blunderbuss"] as Array[StringName], true], "and a gun doesn't dig")
	await _press_mouse(MOUSE_BUTTON_RIGHT)
	equal([_carried(&"blunderbuss"), land.changes() == dug], [0, true], "anything else is thrown with a right click, and piles up nothing")
