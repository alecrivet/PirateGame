class_name ChatRules
extends RefCounted
## The host checks every line and slurs it once so all listeners hear the same thing.

const COUNTS: Array[String] = ["chat.max_length", "chat.per_second", "chat.history"]
const MEASURES: Array[String] = ["chat.range", "chat.visible_seconds", "chat.bubble_seconds", "chat.bubble_height"]

static var _sound: RegEx = RegEx.create_from_string("(?i)s(?!h)|[aeiou]")
var _recent: Dictionary[int, Array] = {}


static func configuration_problem() -> String:
	for key: String in COUNTS + MEASURES:
		var issue: String = Tuning.problem(key)
		if issue != "":
			return issue
		var value: float = Tuning.number(key)
		if not is_finite(value) or value <= 0:
			return "%s must be a positive number" % key
		if key in COUNTS and value != floorf(value):
			return "%s must be a whole number" % key
	return ""


## Empty means the line was refused. Only accepted lines count against the sender.
func accept(sender: int, now: float, text: String, slur: float) -> String:
	var limit: int = int(Tuning.number("chat.max_length"))
	if text.length() > limit:
		return ""
	var times: Array = _recent.get_or_add(sender, [])
	while not times.is_empty() and now - times.front() >= 1.0:
		times.pop_front()
	if times.size() >= Tuning.number("chat.per_second"):
		return ""
	var line: String = JoinForm.single_line(text)
	if line.is_empty() or line == "/me":
		return ""
	times.append(now)
	return _slur(line, mini(roundi(slur), limit - line.length()))


func forget(sender: int) -> void:
	_recent.erase(sender)


## Add one letter per affected word. "Sing sea shanties" becomes "Shing shea shaanties".
static func _slur(line: String, count: int) -> String:
	if count <= 0:
		return line
	var words: PackedStringArray = line.split(" ")
	for i: int in words.size():
		var word: String = words[i]
		if word == "/me" or "://" in word or word.begins_with("www.") or "@" in word:
			continue
		var sound: RegExMatch = _sound.search(word)
		if sound == null:
			continue
		var letter: String = sound.get_string()
		words[i] = word.insert(sound.get_end(), "h" if letter.to_lower() == "s" else letter)
		count -= 1
		if count == 0:
			break
	return " ".join(words)
