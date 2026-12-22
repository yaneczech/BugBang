extends SceneTree
## Loads every script and shader of the game so that parse errors surface at once.
func _initialize() -> void:
	var bad := 0
	for folder in ["core", "view", "ui", "tests", "shaders", ""]:
		for file in DirAccess.get_files_at("res://game/" + folder):
			if file.get_extension() in ["gd", "gdshader"]:
				var item = load("res://game/".path_join(folder).path_join(file))
				if item == null or (item is GDScript and not item.can_instantiate()): bad += 1; print("BAD ", file)
	print("COMPILED, bad: ", bad)
	quit(1 if bad else 0)
