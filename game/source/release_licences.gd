extends SceneTree
## Prints what has to travel with the game: the licences of the engine and of the fonts.
func _initialize() -> void:
	var file := FileAccess.open(OS.get_environment("OUT"), FileAccess.WRITE)
	file.store_string("GODOT ENGINE\n\n%s\n\n" % Engine.get_license_text())
	for name in ["Sansation", "SairaCondensed"]: file.store_string("FONT %s\n\n%s\n\n" % [name, FileAccess.get_file_as_string("res://game/assets/fonts/%s-OFL.txt" % name)])
	file.store_string("THIRD PARTY PARTS OF THE ENGINE\n\n")
	for part in Engine.get_copyright_info():
		file.store_string(part.name + "\n")
		for one in part.parts: file.store_string("  © %s, %s\n" % [", ".join(one.copyright), one.license])
	for name in Engine.get_license_info(): file.store_string("\n%s\n\n%s\n" % [name, Engine.get_license_info()[name]])
	quit()
