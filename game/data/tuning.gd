class_name Tuning
extends RefCounted
## Every adjustable number in the game, read from data/*.json as "file.key".
## A mistake in a key or file stops the game with a clear message instead of using a wrong number.

static var _numbers: Dictionary[String, float] = {}
## As the files have them, whatever was changed since.
static var _usual: Dictionary[String, float] = {}
static var _files: Dictionary[String, bool] = {}


## Ask each time you need it and don't keep the answer: the host can change numbers during play.
static func number(key: String) -> float:
	if _numbers.has(key):
		return _numbers[key]
	var issue: String = problem(key)
	if issue != "":
		_stop(issue)
		return 0.0
	return _numbers[key]


## Changes a number for this run only. Used by simulations and tests.
static func override(key: String, value: float) -> void:
	var issue: String = problem(key)
	if issue != "":
		_stop(issue)
		return
	_numbers[key] = value


## What the file says, even if it was changed for this run.
static func usual(key: String) -> float:
	number(key)
	return _usual[key]


## Returns what is wrong with a key, or "" if it can be used.
static func problem(key: String) -> String:
	var file: String = key.get_slice(".", 0)
	if not _files.has(file):
		var path: String = "res://data/%s.json" % file
		if not FileAccess.file_exists(path):
			return "There is no data file called %s.json" % file
		var text: String = FileAccess.get_file_as_string(path)
		var issue: String = check_text(file + ".json", text)
		if issue != "":
			return issue
		var values: Dictionary = JSON.parse_string(text)
		for title: String in values:
			_numbers["%s.%s" % [file, title]] = values[title]
			_usual["%s.%s" % [file, title]] = values[title]
		_files[file] = true
	if not _numbers.has(key):
		return "%s.json has no number called \"%s\"" % [file, key.get_slice(".", 1)]
	return ""


## Returns what is wrong with the contents of a data file, or "".
static func check_text(file_name: String, text: String) -> String:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return "%s is not valid JSON (line %d: %s)" % [
				file_name, json.get_error_line() + 1, json.get_error_message()]
	if not json.data is Dictionary:
		return "%s must hold a list of named numbers" % file_name
	var values: Dictionary = json.data
	for title: String in values:
		if not values[title] is float:
			return "%s: \"%s\" must be a number" % [file_name, title]
	return ""


static func reload() -> void:
	_numbers.clear()
	_usual.clear()
	_files.clear()


static func _stop(message: String) -> void:
	printerr("Tuning: ", message)
	OS.crash(message) if Engine.get_main_loop() == null else (Engine.get_main_loop() as SceneTree).quit(1)
