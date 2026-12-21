extends NetTestCase
## The backpack screen on top of a real game.

const REAL_TIME := true
const PACK := ItemWorld.BACKPACK
const HOLD := Game.SLOOP

var game: Game
var screen: InventoryScreen


func _init() -> void:
	port = 29500


func before_each() -> void:
	super.before_each()
	game = Game.new()
	game.start_aboard = true
	add_game_branch(game)
	screen = InventoryScreen.new()
	screen.game = game
	add_child(screen)
	game.net.host(Transport.direct_host(port), "Host")
	check(await until(func() -> bool: return game.player != null, 5.0), "started")
	game.player.board(game.ships[HOLD], game.ships[HOLD].layout.points[&"hatch"])
	await wait(0.2)


func after_each() -> void:
	screen.queue_free()
	await super.after_each()


func _slot(where: int, kind: StringName) -> SlotView:
	for view: SlotView in screen._views:
		if view.where == where and view.stack != null and view.stack.kind == kind and view.get_parent() != screen._hotbar:
			return view
	return null


func _empty(where: int) -> SlotView:
	for view: SlotView in screen._views:
		if view.where == where and view.stack == null and view.get_parent() != screen._hotbar:
			return view
	return null


func test_shows_what_is_stored() -> void:
	game.use()
	check(screen.is_open and screen._hold_side.visible, "the hatch opens the hold")
	equal(_slot(HOLD, &"hide").stack.count, 6, "hold")
	equal(_slot(PACK, &"coconut").stack.count, 2, "backpack")
	check("Tough boar skin" in _slot(HOLD, &"hide").tooltip_text, "explains itself")
	check(screen._load.text.begins_with("2.0 / 60") or screen._load.text.begins_with("2 / 60"), "weight, got " + screen._load.text)
	screen.press(KEY_E)
	check(not screen.is_open, "the same key closes it")


func test_mouse_actions() -> void:
	screen.open(HOLD)
	_slot(HOLD, &"hide").sent.emit(_slot(HOLD, &"hide"))
	equal(game.items.pack().total(&"hide"), 6, "shift+click sends it to the backpack")
	_slot(PACK, &"hide").split.emit(_slot(PACK, &"hide"))
	equal(game.items.pack().to_data().filter(func(e: Array) -> bool: return e[1] == "hide").map(func(e: Array) -> int: return e[2]), [3, 3], "right-click splits it")
	var to: SlotView = _empty(HOLD)
	check(to._can_drop_data(Vector2.ZERO, _slot(PACK, &"coconut")), "accepts a stack")
	check(not to._can_drop_data(Vector2.ZERO, "soup"), "and nothing else")
	to._drop_data(Vector2.ZERO, _slot(PACK, &"coconut"))
	equal(game.items.hold(HOLD).total(&"coconut"), 2, "dragging moves it")
	screen._screen._drop_data(Vector2.ZERO, _slot(HOLD, &"rum"))
	equal(game.items.drops.size(), 1, "dragging it off drops it")


func test_keys() -> void:
	check(not screen.press(KEY_ESCAPE), "Escape is for the menu when nothing is open")
	screen.press(KEY_TAB)
	check(screen.is_open and not screen._hold_side.visible, "only the backpack")
	screen.press(KEY_ESCAPE)
	check(not screen.is_open, "closed")
	var bottle: int = game.items.pack().slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.kind == &"coconut")
	screen.press((KEY_1 + bottle) as Key)
	equal(screen.chosen, bottle, "chosen")
	screen.press(KEY_G)
	equal(game.items.pack().total(&"coconut"), 1, "dropped one")
	screen.press(KEY_G, true)
	equal(game.items.pack().total(&"coconut"), 0, "dropped the rest")
	screen.press(KEY_G)
	equal(game.items.drops.size(), 2, "nothing left to drop")


func test_walking_away_closes_the_hold() -> void:
	screen.open(HOLD)
	game.player.board(game.ships[HOLD], Vector3(0, 1.5, -4.0))
	await wait(0.2)
	check(not screen.is_open, "closed")
	screen.open()
	await wait(0.2)
	check(screen.is_open, "the backpack goes along")
	game.net.leave()
	check(not screen.is_open, "leaving closes everything")


func _mouse(at: Vector2, button: MouseButton = MOUSE_BUTTON_NONE, down: bool = false, shift: bool = false) -> void:
	var event: InputEventMouse
	if button == MOUSE_BUTTON_NONE:
		event = InputEventMouseMotion.new()
		event.relative = Vector2(20, 20)
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
	else:
		event = InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		event.shift_pressed = shift
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.position = at
	event.global_position = at
	get_viewport().push_input(event, true)
	await get_tree().process_frame


func _drag(from: Vector2, to: Vector2) -> void:
	await _mouse(from, MOUSE_BUTTON_LEFT, true)
	await _mouse(from + Vector2(15, 15))
	await _mouse(to)
	await _mouse(to, MOUSE_BUTTON_LEFT, false)


## With real mouse events, to catch anything that covers up what should be clicked.
func test_real_mouse() -> void:
	screen.open(HOLD)
	await wait(0.2)
	var hotbar_slot: SlotView = screen._hotbar.get_child(5)
	await _drag(_slot(HOLD, &"club").get_global_rect().get_center(), hotbar_slot.get_global_rect().get_center())
	equal(game.items.pack().at(5).kind if game.items.pack().at(5) != null else &"", &"club", "dragged onto the hotbar")
	equal(game.items.drops.size(), 0, "and not onto the ground")
	var hide_at: Vector2 = _slot(HOLD, &"hide").get_global_rect().get_center()
	await _mouse(hide_at, MOUSE_BUTTON_LEFT, true, true)
	await _mouse(hide_at, MOUSE_BUTTON_LEFT, false, true)
	equal(game.items.pack().total(&"hide"), 6, "shift+click")
	var panel: Rect2 = screen._hold_side.get_global_rect()
	await _drag(_slot(HOLD, &"rum").get_global_rect().get_center(), panel.position + Vector2(5, 5))
	equal(game.items.drops.size(), 0, "letting go on the panel's edge does nothing")
	await _drag(_slot(HOLD, &"rum").get_global_rect().get_center(), Vector2(20, 20))
	equal(game.items.drops.size(), 1, "letting go outside drops it")
