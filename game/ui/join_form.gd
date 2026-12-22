class_name JoinForm
extends RefCounted
## Turns what players type or paste into a name and a place to join.

const DEFAULT_NAME: String = "Pirate"
const MAX_PORT: int = 65535

## Spaces of every kind, line breaks and control characters.
static var _gaps: RegEx = RegEx.create_from_string("[\\p{Z}\\p{Cc}]+")
## Characters nobody can see, which often come along when pasting from a chat or web page.
static var _invisible: RegEx = RegEx.create_from_string("\\p{Cf}+")
static var _digits: RegEx = RegEx.create_from_string("^[0-9]+$")
static var _dotted_numbers: RegEx = RegEx.create_from_string("^[0-9.]+$")
static var _host_name: RegEx = RegEx.create_from_string(
		"^[A-Za-z0-9_-]{1,63}(\\.[A-Za-z0-9_-]{1,63})*$")


static func clean_name(text: String) -> String:
	var cleaned: String = single_line(text).left(Session.MAX_NAME_LENGTH).strip_edges()
	return DEFAULT_NAME if cleaned == "" else cleaned


static func parse_target(text: String) -> JoinTarget:
	var typed: String = single_line(text)
	if typed == "":
		return _invalid("Enter the host's Steam ID or address.")
	if _looks_like_steam_id(typed):
		if typed.length() != 17 or not _matches(_digits, typed):
			return _invalid("That Steam ID isn't right. It should be 17 digits and nothing else. Ask the host to copy it again.")
		var steam: JoinTarget = JoinTarget.new()
		steam.kind = &"steam"
		steam.steam_id = typed.to_int()
		return steam
	if typed.count(":") > 1:
		return _invalid("That address has too many colons. Use one like 100.64.0.5 or 100.64.0.5:%d." % Session.DEFAULT_PORT)
	var address: String = typed.get_slice(":", 0)
	if "/" in typed or not (_matches(_host_name, address) or _is_dotted_numbers(address)):
		return _invalid("That isn't a Steam ID or an address. Paste the host's 17-digit Steam ID, or an address like 100.64.0.5.")
	if _is_dotted_numbers(address) and not address.is_valid_ip_address():
		return _invalid("That address isn't right. It should be four numbers from 0 to 255, like 100.64.0.5.")
	var port: int = _port(typed.get_slice(":", 1)) if ":" in typed else Session.DEFAULT_PORT
	if port == 0:
		return _invalid("The port after the colon must be a number from 1 to %d. Leave off the colon and port to use %d."
				% [MAX_PORT, Session.DEFAULT_PORT])
	var direct: JoinTarget = JoinTarget.new()
	direct.kind = &"direct"
	direct.address = address
	direct.port = port
	return direct


## One line of text with no invisible characters and no extra spaces.
static func single_line(text: String) -> String:
	return _gaps.sub(_invisible.sub(text, "", true), " ", true).strip_edges()


## Only digits, or the 7656 that every player's Steam ID starts with. Dots mean it's an address.
static func _looks_like_steam_id(typed: String) -> bool:
	return _matches(_digits, typed) or (typed.begins_with("7656") and not "." in typed)


## Has a dot and otherwise only digits, so it can't be the name of a PC.
static func _is_dotted_numbers(address: String) -> bool:
	return "." in address and _matches(_dotted_numbers, address)


## Returns 0 when the text isn't a usable port.
static func _port(text: String) -> int:
	# The length check comes first because Godot reports an error for numbers too big to hold.
	if text.length() > 5 or not _matches(_digits, text):
		return 0
	var port: int = text.to_int()
	return port if port <= MAX_PORT else 0


static func _matches(pattern: RegEx, text: String) -> bool:
	return pattern.search(text) != null


static func _invalid(error: String) -> JoinTarget:
	var target: JoinTarget = JoinTarget.new()
	target.error = error
	return target
