extends SceneTree
## The game must reach the menu even when its window is not visible at start.
## Godot --path . -s res://game/tests/covered_start.gd
func _initialize() -> void:
	OS.set_environment("BUGBANG_TEST", "1")   # before anything touches user://
	call_deferred("run")
func run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
	var hidden := Time.get_ticks_msec() + 9000
	while DisplayServer.window_can_draw() and Time.get_ticks_msec() < hidden: await process_frame
	for i in 30: await process_frame
	print("window can draw: ", DisplayServer.window_can_draw())
	var app = load("res://game/main.tscn").instantiate()
	root.add_child(app)
	var began := Time.get_ticks_msec()
	while not (app.scene is MenuScreen) and Time.get_ticks_msec() < began + 15000: await process_frame
	if DisplayServer.window_can_draw(): print("COVERED FAILED: the window never got hidden"); quit(1); return
	var ok: bool = app.scene is MenuScreen
	var empty := Portraits.cache.values().filter(func(t): return t.get_image().is_invisible()).size()
	print("menu after %d ms, portraits %d, empty %d" % [Time.get_ticks_msec() - began, Portraits.cache.size(), empty])
	print("COVERED PASS" if ok and empty == 0 and Portraits.cache.size() > 0 else "COVERED FAILED")
	quit(0 if ok and empty == 0 else 1)
