class_name Options
extends RefCounted
## Command-line options given after "--", such as "--name=Sam" or "--host".

static var _values: Dictionary[String, String] = {}
static var _loaded: bool = false


static func parse(arguments: PackedStringArray) -> Dictionary[String, String]:
	var values: Dictionary[String, String] = {}
	for argument: String in arguments:
		if argument.begins_with("--"):
			var parts: PackedStringArray = argument.substr(2).split("=", true, 1)
			values[parts[0]] = parts[1] if parts.size() > 1 else ""
	return values


static func has(key: String) -> bool:
	_load()
	return _values.has(key)


static func text(key: String, fallback: String = "") -> String:
	_load()
	return _values.get(key, fallback)


static func number(key: String, fallback: float = 0.0) -> float:
	_load()
	return _values[key].to_float() if _values.has(key) else fallback


static func vector(key: String, fallback: Vector3) -> Vector3:
	_load()
	if not _values.has(key):
		return fallback
	var parts: PackedFloat64Array = _values[key].split_floats(",")
	return Vector3(parts[0], parts[1], parts[2]) if parts.size() == 3 else fallback


static func _load() -> void:
	if not _loaded:
		_values = parse(OS.get_cmdline_user_args())
		_loaded = true
