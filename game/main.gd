extends Node
## Entry point. Reads command-line options and opens the right screen.


func _ready() -> void:
	if Options.has("shot"):
		add_child(ScreenshotTaker.new())
	if Options.has("quit-after"):
		get_tree().create_timer(Options.number("quit-after")).timeout.connect(get_tree().quit)
