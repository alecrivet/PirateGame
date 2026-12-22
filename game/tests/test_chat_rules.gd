extends TestCase


func test_chat_settings_are_checked_before_the_first_line() -> void:
	equal(ChatRules.configuration_problem(), "", "shipped settings")
	for key: String in ["chat.history", "chat.range", "chat.per_second", "chat.max_length"]:
		Tuning.override(key, 0.5 if key == "chat.per_second" else -1.0)
		check(key in ChatRules.configuration_problem(), "names the bad setting: " + key)
		Tuning.reload()


func test_host_checks_length_and_keeps_plain_unicode_on_one_line() -> void:
	var chat: ChatRules = ChatRules.new()
	equal(chat.accept(2, 0, "  \n\t", 0), "", "blank")
	equal(chat.accept(2, 0, "/me   ", 0), "", "empty action")
	var limit: int = int(Tuning.number("chat.max_length"))
	var long_word: String = "船".repeat(limit)
	equal(chat.accept(2, 0, long_word + "!", 0), "", "too long")
	equal(chat.accept(2, 0, long_word, 0), long_word, "counts characters")
	var words: String = " [b]Été[/b]\nשלום\u2028船\t⚓\u202e "
	equal(chat.accept(2, 0, words, 0), "[b]Été[/b] שלום 船 ⚓", "no forged lines")


func test_rate_is_per_sender_and_expires_one_line_at_a_time() -> void:
	var chat: ChatRules = ChatRules.new()
	var allowed: int = int(Tuning.number("chat.per_second"))
	for i: int in allowed:
		equal(chat.accept(7, i * 0.1, "ahoy", 0), "ahoy", "burst")
	equal(chat.accept(7, 0.99, "more", 0), "", "slow down")
	equal(chat.accept(9, 0.99, "aye", 0), "aye", "someone else")
	equal(chat.accept(7, 1.0, "now", 0), "now", "first slot back")
	equal(chat.accept(7, 1.0, "again", 0), "", "no second slot yet")
	chat.forget(7)
	equal(chat.accept(7, 1.0, "back", 0), "back", "new arrival")


func test_a_condition_slurs_more_at_each_level_without_breaking_actions_or_links() -> void:
	var chat: ChatRules = ChatRules.new()
	var words: String = "/me https://sea.test sings six sea shanties"
	var last: String = words
	for level: int in [1, 2, 3]:
		var speech: float = Conditions.from_data({"drunk": level}).stat(&"slur")
		var said: String = chat.accept(5, level, words, speech)
		check(said.length() > last.length(), "level %d: %s" % [level, said])
		check(said.begins_with("/me https://sea.test "), "keep action and link")
		last = said
	var limit: int = int(Tuning.number("chat.max_length"))
	var full: String = "s".repeat(limit)
	equal(chat.accept(5, 4, full, 3), full, "never drop letters to fit")
