extends TestCase
## The rules for items and storage, with no game around them.


func _stack(kind: StringName, count: int, extras: Dictionary = {}) -> ItemStack:
	return ItemStack.new(kind, count, extras)


func _filled(size: int, stacks: Array[ItemStack]) -> Storage:
	var storage: Storage = Storage.new(size)
	for stack: ItemStack in stacks:
		storage.add(stack)
	return storage


func _describe(storage: Storage) -> String:
	return JSON.stringify(storage.to_data())


func test_shipped_items_are_valid() -> void:
	equal(ItemCatalog.check_text(FileAccess.get_file_as_string(ItemCatalog.PATH)), "", "items.json")
	check(ItemCatalog.kinds().size() >= 7, "all there")
	equal(ItemCatalog.kind(&"rum").title, "Rum", "name")
	check(ItemCatalog.kind(&"dragon") == null, "unknown")
	equal(Tuning.check_text("inventory.json", FileAccess.get_file_as_string("res://data/inventory.json")), "", "inventory.json")


func test_mistakes_name_the_item() -> void:
	var good: Dictionary = {"name": "Rum", "category": "drink", "weight": 1, "stack": 6, "model": "item_rum", "about": "Hic."}
	var wrong: Dictionary[String, Array] = {
		"items.json: \"rum\" has no \"weight\"": ["weight", null],
		"items.json: \"rum\": \"stack\" must be a whole number, at least 1": ["stack", 0],
		"items.json: \"rum\": \"weight\" can't be negative": ["weight", -1],
		"items.json: \"rum\": \"name\" must be text": ["name", 5],
		"items.json: \"rum\": there is no category called \"soup\"": ["category", "soup"],
		"items.json: \"rum\": there is no model called \"item_soup\"": ["model", "item_soup"],
		"items.json: \"rum\" has an unknown setting called \"wieght\"": ["wieght", 1],
		"items.json: \"rum\": \"start_in_hold\" must be a whole number, at least 1": ["start_in_hold", 1.5],
	}
	equal(ItemCatalog.check_text(JSON.stringify({"rum": good})), "", "a good one")
	for message: String in wrong:
		var bad: Dictionary = good.duplicate()
		if wrong[message][1] == null:
			bad.erase(wrong[message][0])
		else:
			bad[wrong[message][0]] = wrong[message][1]
		equal(ItemCatalog.check_text(JSON.stringify({"rum": bad})), message, "message")
	check(ItemCatalog.check_text("{").begins_with("items.json is not valid JSON"), "broken file")


func test_adding_fills_stacks_first_then_empty_slots() -> void:
	var storage: Storage = _filled(3, [_stack(&"rum", 4)])
	equal(storage.add(_stack(&"rum", 5)), 0, "all fit")
	equal([storage.slots[0].count, storage.slots[1].count], [6, 3], "topped up, then a new stack")
	equal(storage.add(_stack(&"rum", 20)), 11, "what didn't fit")
	equal(storage.total(&"rum"), 18, "full")


func test_different_extras_stay_apart() -> void:
	var storage: Storage = _filled(4, [_stack(&"rum", 2), _stack(&"rum", 2, {"age": 3})])
	equal(storage.total(&"rum"), 4, "both kept")
	check(storage.slots[1] != null, "in separate slots")
	check(Storage.move(storage, 0, storage, 1, 1) == false, "part of a stack can't push out a different one")


func test_moving() -> void:
	var from: Storage = _filled(3, [_stack(&"rum", 5), _stack(&"stone", 3)])
	var to: Storage = _filled(3, [_stack(&"rum", 4)])
	check(Storage.move(from, 0, to, 2, 2), "part of a stack to an empty slot")
	equal([from.slots[0].count, to.slots[2].count], [3, 2], "split")
	check(Storage.move(from, 0, to, 0, 3), "onto the same kind")
	equal([from.slots[0].count, to.slots[0].count], [1, 6], "as many as fit, the rest stay")
	check(Storage.move(from, 1, to, 0, 3), "onto another kind")
	equal([from.slots[1].kind, to.slots[0].kind], [&"rum", &"stone"], "swapped")
	check(not Storage.move(from, 2, to, 1, 1), "nothing there")
	check(not Storage.move(from, 0, to, 9, 1), "no such slot")
	check(not Storage.move(from, -1, to, 0, 1), "no such slot")
	check(not Storage.move(from, 0, to, 1, 0), "none")
	var before: String = _describe(from)
	check(not Storage.move(from, 0, from, 0, 1), "onto itself")
	equal(_describe(from), before, "unchanged")


func test_sending_moves_what_fits() -> void:
	var from: Storage = _filled(1, [_stack(&"rum", 6)])
	var to: Storage = _filled(1, [_stack(&"rum", 4)])
	check(Storage.send(from, 0, to), "some")
	equal([from.total(&"rum"), to.total(&"rum")], [4, 6], "the rest stays")
	check(not Storage.send(from, 0, to), "no room left")


func test_weight_and_sorting() -> void:
	var storage: Storage = _filled(6, [_stack(&"stone", 2), _stack(&"rum", 3)])
	near(storage.weight(), 9.0, 0.001, "weight")
	Storage.move(storage, 1, storage, 4, 1)
	Storage.move(storage, 0, storage, 5, 1)
	storage.sort()
	equal(storage.to_data(), [[0, "stone", 2], [1, "rum", 3]], "joined up, in the order of the data file")


func test_nothing_is_ever_copied_or_lost() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 32
	var kinds: Array[StringName] = ItemCatalog.kinds().keys()
	var boxes: Array[Storage] = [Storage.new(6), Storage.new(9), Storage.new(4)]
	for i: int in 40:
		var extras: Dictionary = {"age": 1} if random.randf() < 0.2 else {}
		boxes[random.randi_range(0, 2)].add(_stack(kinds[random.randi_range(0, kinds.size() - 1)], random.randi_range(1, 9), extras))
	var before: Dictionary[StringName, int] = _totals(boxes, kinds)
	for i: int in 20000:
		var from: Storage = boxes[random.randi_range(0, 2)]
		var to: Storage = boxes[random.randi_range(0, 2)]
		var slot: int = random.randi_range(-1, 9)
		match random.randi_range(0, 9):
			0:
				Storage.send(from, slot, to)
			1:
				from.sort()
			2:
				var taken: ItemStack = from.take(slot, random.randi_range(-1, 5))
				if taken != null:
					equal(from.add(taken), 0, "what was taken fits back")
			_:
				Storage.move(from, slot, to, random.randi_range(-1, 9), random.randi_range(-1, 12))
		for box: Storage in boxes:
			for stack: ItemStack in box.slots:
				if stack != null and (stack.count < 1 or stack.count > ItemCatalog.kind(stack.kind).stack):
					check(false, "step %d left %d %s in a slot" % [i, stack.count, stack.kind])
					return
	equal(_totals(boxes, kinds), before, "totals")


func _totals(boxes: Array[Storage], kinds: Array[StringName]) -> Dictionary[StringName, int]:
	var totals: Dictionary[StringName, int] = {}
	for kind: StringName in kinds:
		for box: Storage in boxes:
			totals[kind] = totals.get(kind, 0) + box.total(kind)
	return totals


func test_saving_and_loading() -> void:
	var storage: Storage = _filled(5, [_stack(&"rum", 6), _stack(&"rum", 2, {"age": 3}), _stack(&"club", 1)])
	Storage.move(storage, 2, storage, 4, 1)
	var loaded: Storage = Storage.new(5)
	loaded.load_data(JSON.parse_string(JSON.stringify(storage.to_data())))
	equal(_describe(loaded), _describe(storage), "the same after a trip through a file")
	check(loaded.slots[1].matches(storage.slots[1]), "and still merges with the original")


func test_loading_something_odd_keeps_the_rest() -> void:
	var storage: Storage = Storage.new(4)
	storage.load_data([[0, "unicorn", 1], [1, "rum", 2], [9, "rum", 2], [2, "rum", 8], "soup", [3], [3, "stone", -1]])
	equal(storage.to_data(), [[1, "rum", 4], [2, "rum", 6]], "known items in real slots, with what a stack can't hold moved over")
