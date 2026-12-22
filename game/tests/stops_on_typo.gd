extends SceneTree
## Run by test_catalog_file.gd as a game of its own, because a mistake in a catalog ends it.

const PATH: String = "user://typo_catalog.json"


func _initialize() -> void:
	var check: Callable = func(text: String) -> String:
		return CatalogFile.problem(PATH, "named hats", text, func(_id: String, hat: Variant) -> String:
			return "" if (hat as Dictionary).has("size") else " has no \"size\"")
	if CatalogFile.read(PATH, "Hats", check) != "":
		quit(0)
