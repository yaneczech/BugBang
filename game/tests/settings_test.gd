extends SceneTree
## Every choice in the settings, by mouse: does it reach the picture and the file?
## Godot --path . -s res://game/tests/settings_test.gd   (DIR=/out saves screenshots)
var app
var bad := 0
var out := OS.get_environment("DIR")
func _initialize() -> void:
	OS.set_environment("BUGBANG_TEST", "1")   # before anything touches user://
	run.call_deferred()
	create_timer(55.0, true, false, true).timeout.connect(func(): print("FAIL  took too long"); quit(1))
func _process(delta: float) -> bool:
	if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false, delta)
	return false
func expect(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: bad += 1
func rest(sec: float) -> void: await create_timer(sec, true, false, true).timeout
func shot(label: String) -> void:
	if out == "": return
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, label], 0.9)
func calm() -> void:
	await rest(0.3)
	while app.scene == null or app.swapping or app.curtain.color.a > 0.0: await process_frame
	await rest(0.1)
func quiet(view: BattleView) -> void:
	while is_instance_valid(view) and view.busy and not view.over: await process_frame
func click(at: Vector2) -> void:
	var real := root.get_final_transform() * at
	var move := InputEventMouseMotion.new(); move.position = real; move.global_position = real
	root.push_input(move)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT; event.pressed = down; event.position = real; event.global_position = real
		root.push_input(event)
	await process_frame
	await process_frame
func chip(caption: String) -> Chip:
	for node in root.find_children("*", "", true, false):
		if node is Chip and node.is_visible_in_tree() and node.caption == caption: return node
	return null
func press(caption: String) -> void:
	var c := chip(caption)
	expect(c != null, "button '%s' exists" % caption)
	if c != null: await click(c.get_global_rect().get_center())
func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new(); event.physical_keycode = code; event.keycode = code; event.pressed = down
		root.push_input(event)
		await process_frame
func choose(label: String, index: int) -> void:
	var y: float = app.overlay.rows.filter(func(r): return r[0] == label)[0][1]
	for node in app.overlay.page.get_children():
		if node is Choice and absf(node.position.y - y - 11) < 1.0:
			await click(node.get_global_rect().position + node.cell(index).get_center())
			return      # the page may have been built anew
func stored() -> Dictionary: return JSON.parse_string(FileAccess.get_file_as_string(app.SETTINGS))
func run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, true)
	app = load("res://game/main.tscn").instantiate()
	root.add_child(app)
	await calm()
	app.default_settings()
	app.settings.merge({"coached": true, "coached_duel": true, "coached_puzzle": true, "puzzles": {"rhino0": 3}}, true)
	await press("Nastavení a nápověda"); await rest(0.4); await shot("menu")
	var stage: Stage = app.scene.stage
	expect(Graphics.level() == 2 and app.overlay.tab == 0, "the menu opens the picture settings, set to the best")
	await choose("Kvalita", 0)
	expect(not stage.environment.ssao_enabled and not stage.attributes.dof_blur_far_enabled and root.msaa_3d == Viewport.MSAA_DISABLED and stage.sun.shadow_enabled, "the lowest quality is applied at once")
	await rest(0.4); await shot("low")
	await choose("Stíny", 0)
	expect(not stage.sun.shadow_enabled and Graphics.level() == 3, "a single choice makes the quality one's own")
	await choose("Kvalita", 3); expect(Graphics.now.shadows == 0, "Vlastní itself cannot be picked")
	await choose("Kvalita", 2)
	expect(stage.sun.shadow_enabled and root.msaa_3d == Viewport.MSAA_4X and stage.environment.ssao_enabled, "and the best quality brings all back")
	await choose("Ostrost obrazu", 3); expect(is_equal_approx(root.scaling_3d_scale, 0.5), "a fixed sharpness holds")
	var pace: Pace = app.get_children().filter(func(n): return n is Pace)[0]
	await choose("Ostrost obrazu", 0); expect(is_equal_approx(root.scaling_3d_scale, Pace.STEPS[pace.step]), "or is left to the measuring")
	await choose("Snímky za sekundu", 1); expect(Engine.max_fps == 60, "frames are capped")
	await choose("Počítadlo snímků", 1); expect(app.counter.visible, "the counter shows")
	expect(int(stored().fps) == 1 and int(stored().counter) == 1, "the choices are written down")
	await press("Zvuk a hra"); await rest(0.3); await shot("sound")
	await choose("Otřesy kamery", 0); stage.trauma = 0.0; stage.shake(1.0); expect(stage.trauma == 0.0, "the camera keeps still")
	await press("Ukázat znovu"); expect(not app.settings.coached and not app.settings.coached_duel, "the first advice comes again")
	app.settings.music = 0.1
	await press("Vrátit výchozí")
	expect(app.settings.music == 0.7 and Engine.max_fps == 0 and not app.counter.visible and app.settings.puzzles.has("rhino0"), "defaults come back, the stars stay")
	await press("Jak hrát"); await rest(0.3); await shot("help")
	await press("Ovládání"); await rest(0.3); await shot("keys")
	await press("Hotovo"); expect(app.overlay == null, "Hotovo closes it")
	Graphics.read({"shadows": 99.0, "edges": "x", "sharp": -4})
	expect(Graphics.now.shadows == 2 and Graphics.now.edges == 2 and Graphics.now.sharp == 0, "a damaged file does no harm")
	app.settings.merge({"coached": true, "coached_duel": true, "counter": 1}, true); app.apply_settings()
	app.cpu = 1; app.picks = [["rhino", "stag", "dung"], ["scout", "click", "diver"]]
	app.show_duel(app.new_duel()); await calm(); await rest(1.0); await shot("battle")
	await key(KEY_ESCAPE); await rest(0.2)
	expect(app.overlay.tab == 2, "a pause opens with the rules"); await press("Grafika"); await rest(0.3); await shot("pause")
	await choose("Kvalita", 0); expect(not app.battle_view.stage.environment.ssao_enabled, "the battle changes under your eyes")
	await press("Zpět do hry"); expect(app.battle_view.hud.visible, "and goes on")
	app.default_settings(); app.forget_match()
	print("SETTINGS PASS" if bad == 0 else "SETTINGS FAILED %d" % bad)
	quit(bad)
