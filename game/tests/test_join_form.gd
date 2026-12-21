extends TestCase

const STEAM_ID_HELP: String = "That Steam ID isn't right. It should be 17 digits and nothing else. Ask the host to copy it again."
const PORT_HELP: String = "The port after the colon must be a number from 1 to 65535. Leave off the colon and port to use 27777."
const COLON_HELP: String = "That address has too many colons. Use one like 100.64.0.5 or 100.64.0.5:27777."
const NUMBERS_HELP: String = "That address isn't right. It should be four numbers from 0 to 255, like 100.64.0.5."
const OTHER_HELP: String = "That isn't a Steam ID or an address. Paste the host's 17-digit Steam ID, or an address like 100.64.0.5."


func _name(text: String, expected: String) -> void:
	equal(JoinForm.clean_name(text), expected, "name from %s" % JSON.stringify(text.left(40)))


func _direct(text: String, address: String, port: int) -> void:
	var target: JoinTarget = JoinForm.parse_target(text)
	var label: String = JSON.stringify(text)
	equal(target.kind, &"direct", "kind of %s" % label)
	equal(target.address, address, "address in %s" % label)
	equal(target.port, port, "port in %s" % label)
	equal(target.steam_id, 0, "Steam ID in %s" % label)
	equal(target.error, "", "error for %s" % label)


func _steam(text: String, id: int) -> void:
	var target: JoinTarget = JoinForm.parse_target(text)
	var label: String = JSON.stringify(text)
	equal(target.kind, &"steam", "kind of %s" % label)
	equal(target.steam_id, id, "Steam ID in %s" % label)
	equal(target.address, "", "address in %s" % label)
	equal(target.port, 0, "port in %s" % label)
	equal(target.error, "", "error for %s" % label)


func _invalid(text: String, error: String) -> void:
	var target: JoinTarget = JoinForm.parse_target(text)
	var label: String = JSON.stringify(text.left(40))
	equal(target.kind, &"invalid", "kind of %s" % label)
	equal(target.error, error, "error for %s" % label)
	equal(target.steam_id, 0, "Steam ID in %s" % label)
	equal(target.address, "", "address in %s" % label)
	equal(target.port, 0, "port in %s" % label)


func test_names_are_trimmed() -> void:
	_name("Sam", "Sam")
	_name("  Red Beard \n", "Red Beard")


func test_empty_names_become_pirate() -> void:
	_name("", "Pirate")
	_name(" \t\r\n ", "Pirate")
	# Only a no-break space and a zero-width space, which look empty.
	_name("\u00a0\u200b", "Pirate")


func test_long_names_are_cut_to_20_characters() -> void:
	_name("12345678901234567890", "12345678901234567890")
	_name("123456789012345678901", "12345678901234567890")
	_name("x".repeat(200), "x".repeat(20))


func test_cutting_a_name_leaves_no_space_at_the_end() -> void:
	_name("Captain of the Seven Seas", "Captain of the Seven")
	_name("Captain of the Seve Seas", "Captain of the Seve")


func test_names_stay_on_one_line() -> void:
	_name("Red\r\nBeard", "Red Beard")
	_name("Red\tBeard", "Red Beard")
	_name("Red \u0007  Beard", "Red Beard")
	# A right-to-left override would turn the rest of the name around.
	_name("Red\u202eBeard", "RedBeard")


func test_names_keep_other_alphabets_and_emoji() -> void:
	_name("Zoë 海賊 🏴", "Zoë 海賊 🏴")


func test_steam_id() -> void:
	_steam("76561197960287930", 76561197960287930)
	_steam("  76561197960287930 \r\n", 76561197960287930)
	_steam("\u200b76561197960287930\u00a0", 76561197960287930)


func test_wrong_steam_id_gives_a_message() -> void:
	for text: String in ["7656abc!", "7656119796028793", "765611979602879300", "7656119796O287930",
			"7656 1197 9602 87930", "76561197960287930:27777", "123", "9".repeat(200)]:
		_invalid(text, STEAM_ID_HELP)


func test_address_without_a_port_uses_the_usual_one() -> void:
	_direct("100.64.0.5", "100.64.0.5", Session.DEFAULT_PORT)
	_direct(" 100.64.0.5\n", "100.64.0.5", 27777)


func test_address_with_a_port() -> void:
	_direct("100.64.0.5:1", "100.64.0.5", 1)
	_direct("100.64.0.5:65535", "100.64.0.5", 65535)


func test_address_can_be_a_name() -> void:
	_direct("localhost", "localhost", 27777)
	_direct("DESKTOP-4F_2", "DESKTOP-4F_2", 27777)
	_direct("my-pc.tailnet.ts.net:28000", "my-pc.tailnet.ts.net", 28000)


func test_wrong_port_gives_a_message() -> void:
	for port: String in ["99999", "65536", "0", "-1", "", "abc", "27 777", "+80", "9".repeat(200)]:
		_invalid("100.64.0.5:" + port, PORT_HELP)


func test_too_many_colons_gives_a_message() -> void:
	for text: String in ["100.64.0.5:27777:1", "::1", "[::1]:27777", "fd7a:115c:a1e0::5"]:
		_invalid(text, COLON_HELP)


func test_wrong_numbers_in_an_address_give_a_message() -> void:
	for text: String in ["100.64.0.256", "100.64.0", "100.64.0.5.6", "100.64..5", "100.64.0.5.",
			"999999999999999999999.1.1.1", "300.1.1.1:27777"]:
		_invalid(text, NUMBERS_HELP)


func test_empty_target_gives_a_message() -> void:
	for text: String in ["", "   ", "\r\n\t", "\u200b"]:
		_invalid(text, "Enter the host's Steam ID or address.")


func test_other_text_gives_a_message() -> void:
	for text: String in ["join me!", ":27777", ":", "my pc", "http://100.64.0.5",
			"steamcommunity.com/profiles/76561197960287930", "pc..net", "x".repeat(200), "🏴"]:
		_invalid(text, OTHER_HELP)
