class_name CatalogFile
extends RefCounted
## Reads a catalog: a JSON file in res://data. A mistake in one stops the game with a message.


## The file's text once it passes. Otherwise stops the game and returns "".
## check is func(text: String) -> String, the catalog's own check_text. label starts the message.
static func read(path: String, label: String, check: Callable) -> String:
	var text: String = FileAccess.get_file_as_string(path)
	var issue: String = check.call(text)
	if issue == "":
		return text
	stop(label, issue)
	return ""


## The first mistake in a list of named entries, or "". what finishes "must hold a list of ...".
## check is func(id: String, entry: Variant) -> String, whose message continues a sentence
## that starts with the entry's name.
static func problem(path: String, what: String, text: String, check: Callable) -> String:
	var json: JSON = JSON.new()
	var issue: String = json_problem(path, text, json)
	if issue != "":
		return issue
	if not json.data is Dictionary:
		return "%s must hold a list of %s" % [path.get_file(), what]
	for id: String in json.data:
		issue = check.call(id, json.data[id])
		if issue != "":
			return "%s: \"%s\"%s" % [path.get_file(), id, issue]
	return ""


## Only whether it's JSON, for a file that isn't a list of named entries. Pass json to keep the data.
static func json_problem(path: String, text: String, json: JSON = JSON.new()) -> String:
	if json.parse(text) == OK:
		return ""
	return "%s is not valid JSON (line %d: %s)" % [path.get_file(), json.get_error_line() + 1, json.get_error_message()]


## Ends the game with a message.
static func stop(label: String, issue: String) -> void:
	printerr(label, ": ", issue)
	(Engine.get_main_loop() as SceneTree).quit(1)
