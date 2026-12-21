class_name SimMain
extends Node
## Runs one scenario for a list of seeds, as fast as possible. tools/simulate.py starts this in
## several processes at once and puts the results together:
##   godot --headless --path game res://sim/sim_main.tscn -- --scenario=toy --first-seed=1 --runs=10
##   --set=ship.max_speed=5,world.island_distance=300    numbers to change
##   --shard=0 --shards=4                                run only every fourth seed
## Prints "SEED n" before and "RUN {json}" after each run, or "PROBLEM text" and stops.


## Notices script errors, and rules that complain in the error output as Tuning does.
## Godot carries on after either, which would leave wrong results looking right.
class ErrorWatch extends Logger:
	var first: String = ""

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT and first == "":
			first = rationale if rationale != "" else code

	func _log_message(message: String, error: bool) -> void:
		if error and first == "":
			first = message.strip_edges()


func _ready() -> void:
	var watch: ErrorWatch = ErrorWatch.new()
	OS.add_logger(watch)
	var problem: String = _run_all(watch)
	OS.remove_logger(watch)
	if problem != "":
		print("PROBLEM ", problem)
	get_tree().quit(1 if problem != "" else 0)


## Returns what went wrong, or "".
func _run_all(watch: ErrorWatch) -> String:
	var title: String = Options.text("scenario")
	var path: String = "res://sim/%s_scenario.gd" % title
	if not ResourceLoader.exists(path):
		return "There is no scenario called \"%s\". Known scenarios: %s" % [title, ", ".join(_known())]
	var script: GDScript = load(path) as GDScript
	if script == null or not script.can_instantiate() or not script.new() is Scenario:
		return "%s is not a working Scenario" % path
	var options: Dictionary[String, float] = {}
	var problem: String = parse_options(Options.text("set"), options)
	if problem != "":
		return problem
	var first: int = Options.text("first-seed", "1").to_int()
	var shards: int = int(Options.number("shards", 1))
	for run_seed: int in range(first + int(Options.number("shard")), first + int(Options.number("runs", 1)), shards):
		print("SEED ", run_seed)
		var results: Dictionary = run_once(script, run_seed, options)
		problem = watch.first if watch.first != "" else problem_with(results)
		if problem != "":
			return "Seed %d: %s" % [run_seed, problem]
		results["seed"] = run_seed
		print("RUN ", JSON.stringify(results, "", true, true))
	_start_fresh(options)
	print("LIMITS ", JSON.stringify(_limits_as_lists((script.new() as Scenario).limits()), "", true, true))
	return watch.first


## Does one run that nothing before it can affect.
static func run_once(script: GDScript, run_seed: int, options: Dictionary) -> Dictionary:
	_start_fresh(options)
	# Rules must not use global randomness, but if one does, it still gives the same results every time.
	seed(run_seed)
	return (script.new() as Scenario).run(run_seed, options)


## Reads "ship.max_speed=5,ship.wheel_reach=3" into options. Returns what is wrong with it, or "".
static func parse_options(text: String, options: Dictionary[String, float]) -> String:
	for setting: String in text.split(",", false):
		var parts: PackedStringArray = setting.split("=")
		if parts.size() != 2 or not parts[1].is_valid_float():
			return "--set needs data.key=number, not \"%s\"" % setting
		var problem: String = Tuning.problem(parts[0])
		if problem != "":
			return problem
		options[parts[0]] = parts[1].to_float()
	return ""


## Returns why results can't go in a report, or "".
static func problem_with(results: Dictionary) -> String:
	if not results.get("arrived") is bool:
		return "\"arrived\" must be true or false"
	for title: Variant in results:
		var value: Variant = results[title]
		var usable: bool = value is bool or value is int or value is String \
				or (value is float and is_finite(value))
		if not usable:
			return "\"%s\" must be a plain number, true, false or text, not %s" % [title, value]
	return ""


static func _start_fresh(options: Dictionary) -> void:
	Tuning.reload()
	for key: String in options:
		Tuning.override(key, options[key])


## JSON has no infinity, so an open side becomes null.
static func _limits_as_lists(limits: Dictionary[String, Vector2]) -> Dictionary:
	var lists: Dictionary = {}
	for title: String in limits:
		var allowed: Vector2 = limits[title]
		lists[title] = [null if is_inf(allowed.x) else allowed.x, null if is_inf(allowed.y) else allowed.y]
	return lists


static func _known() -> PackedStringArray:
	var titles: PackedStringArray = []
	for file: String in DirAccess.get_files_at("res://sim"):
		if file.ends_with("_scenario.gd"):
			titles.append(file.trim_suffix("_scenario.gd"))
	return titles
