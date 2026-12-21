extends Node
## Runs one test file: godot --headless --path game res://tests/run.tscn -- --file=res://tests/test_x.gd


func _ready() -> void:
	# Never touch what the person using this PC has chosen.
	Settings.use_file("")
	var script: GDScript = load(Options.text("file")) as GDScript
	if script == null or not script.can_instantiate():
		_finish(0, 1)
		return
	var ran: int = 0
	var failed: int = 0
	var only: String = Options.text("only")
	var shard: int = int(Options.number("shard"))
	var shards: int = int(Options.number("shards", 1))
	var index: int = -1
	var case: TestCase = script.new() as TestCase
	add_child(case)
	for method: Dictionary in script.get_script_method_list():
		var title: String = method["name"]
		if not title.begins_with("test_") or (only != "" and not only in title):
			continue
		index += 1
		if index % shards != shard:
			continue
		case.failures.clear()
		await case.before_each()
		await case.call(title)
		await case.after_each()
		ran += 1
		if case.failures.is_empty():
			print("  ok    ", title)
		else:
			failed += 1
			print("  FAIL  ", title)
			for failure: String in case.failures:
				print("          ", failure)
	_finish(ran, failed, shards > 1)


func _finish(ran: int, failed: int, may_be_empty: bool = false) -> void:
	print("RESULT ran=%d failed=%d" % [ran, failed])
	get_tree().quit(1 if failed > 0 or (ran == 0 and not may_be_empty) else 0)
