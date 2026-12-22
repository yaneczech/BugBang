extends SceneTree
## Turns the generated sources into game textures (alpha keys, normal maps, grain).
## Godot --headless --path . -s res://game/source/process_textures.gd
func _initialize() -> void:
	var from := ProjectSettings.globalize_path("res://game/source/textures/")
	var to := ProjectSettings.globalize_path("res://game/assets/textures/")
	for label in ["soil", "moss", "cliff", "enamel", "garden", "tray"]:
		var image := Image.load_from_file(from + label + ".png")
		image.convert(Image.FORMAT_RGB8)
		if label == "enamel":
			image.save_png(to + label + ".png")
		else:
			image.save_jpg(to + label + ".jpg", 0.93)
		if label in ["soil", "moss", "cliff"]:
			var bump: Image = image.duplicate()
			bump.convert(Image.FORMAT_L8)
			bump.convert(Image.FORMAT_RGBA8)
			bump.bump_map_to_normal_map(5.0 if label != "moss" else 7.0)
			bump.save_png(to + label + "_n.png")
	for label in ["leaf", "cap"]:
		var image := Image.load_from_file(from + label + ".png")
		image.convert(Image.FORMAT_RGBA8)
		for y in image.get_height():
			for x in image.get_width():
				var c := image.get_pixel(x, y)
				var key := minf(c.r, c.b) - c.g
				if key > 0.25:
					image.set_pixel(x, y, Color(0.35, 0.22, 0.12, 0))
				elif key > 0.05:
					image.set_pixel(x, y, Color(minf(c.r, c.g * 1.4), c.g, minf(c.b, c.g * 1.1), 1.0 - key * 2.0))
		image.save_png(to + label + ".png")
	quit()
