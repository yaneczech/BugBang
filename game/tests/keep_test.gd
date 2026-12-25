extends SceneTree
## Puzzles and unfinished matches through the real app: mouse, hint, restart, stars, resume.
## Godot --path . -s res://game/tests/keep_test.gd   (DIR=/out saves screenshots)
var app
var bad := 0
var out := OS.get_environment("DIR")
func _initialize() -> void:
	OS.set_environment("BUGBANG_TEST", "1")   # before anything touches user://
	run.call_deferred()
	create_timer(80.0, true, false, true).timeout.connect(func(): print("FAIL  took too long"); quit(1))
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
func run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, true)
	app = load("res://game/main.tscn").instantiate()
	root.add_child(app)
	await calm()
	app.settings.merge({"coached": true, "coached_duel": true, "coached_puzzle": true, "tempo": 1.25, "puzzles": {}}, true)
	app.forget_match()
	# The picture adapts to the graphics card.
	var pace: Pace = app.get_children().filter(func(n): return n is Pace)[0]
	pace.set_process(false); pace.step = 0; pace.apply()
	for i in Pace.WINDOW: pace.judge(20.0)
	expect(pace.step == 1 and is_equal_approx(root.scaling_3d_scale, Pace.STEPS[1]), "a slow picture gets fewer pixels")
	for i in Pace.WINDOW * 9: pace.judge(20.0)
	expect(pace.step == Pace.STEPS.size() - 1, "but never too few")
	for i in Pace.WINDOW * 9: pace.judge(9.0)
	expect(pace.step == Pace.STEPS.size() - 1, "a good pace is left alone")
	for i in Pace.WINDOW * 9: pace.judge(4.0)
	expect(pace.step == 0, "a fast one gets sharp again")
	# Puzzles.
	await press("Hlavolamy"); await calm()
	expect(app.scene is PuzzleScreen and app.scene.spots.size() == 24, "the list of puzzles opens")
	await click(app.scene.spots[0].get_center()); await calm(); await rest(1.6)
	var view: BattleView = app.battle_view
	expect(view != null and view.battle.puzzle, "clicking a badge opens the puzzle")
	var plan: Array = view.riddle.plan[0]
	for i in 3: await press("Poradit")
	expect(view.clue == 3 and view.terrain.lines.layers["clue"].visible, "the hint marks a cell"); await shot("clue")
	await press("Znovu"); await calm()
	expect(app.battle_view != view and app.battle_view.battle.ap == Puzzles.LIST[0].ap, "Znovu starts over")
	view = app.battle_view; await rest(1.6)
	view.issue({"t": "move", "id": plan[0], "to": plan[1]}); await quiet(view)
	await key(KEY_SPACE); await rest(0.3)
	expect(app.battle_view == view, "Space does not throw the attempt away")
	await key(KEY_2); await click(view.hud.project(view.ground(plan[3])))
	while app.battle_view != null: await process_frame
	await calm(); await rest(1.0); await shot("solved")
	expect(app.scene is PuzzleScreen and app.scene.stars(0) == 2, "solving it for par brings both stars")
	var stored = JSON.parse_string(FileAccess.get_file_as_string(app.SETTINGS))
	expect(int(stored.puzzles.get("rhino0", 0)) == Puzzles.LIST[0].par, "the stars are written down")
	expect(app.scene.upcoming() == 1, "the next one is offered")
	# A cocoon lost, or giving up, means another try, never a star.
	app.show_puzzle(1); await calm(); view = app.battle_view
	view.battle.end_turn(); view.run_log()
	while app.battle_view == view or app.battle_view == null: await process_frame
	await calm()
	expect(app.battle_view.riddle.id == "stag0" and not app.settings.puzzles.has("stag0"), "a failure opens the same puzzle again")
	app.battle_view.paused = false; await key(KEY_ESCAPE); await press("Zpět na výběr"); await calm()
	expect(app.scene is PuzzleScreen, "the pause menu leads back to the list")
	# A match against the computer, left in the middle.
	app.cpu = 1; app.picks = [["rhino", "stag", "dung"], ["scout", "click", "diver"]]
	app.show_duel(app.new_duel()); await calm(); view = app.battle_view; await rest(0.5)
	var hero := view.battle.team(0)[0]
	view.issue({"t": "move", "id": hero.id, "to": view.routes.keys()[0]}); await quiet(view)
	view.issue({"t": "skill", "id": hero.id, "skill": "brace", "at": hero.pos, "drop": Vector2i(99, 99)}); await quiet(view); await rest(0.2)
	var mark := view.battle.checksum()
	await key(KEY_ESCAPE); await rest(0.2); await shot("pause"); await press("Opustit zápas"); await calm()
	await shot("menu")
	await press("Dohrát zápas"); await calm(); await rest(1.0)
	view = app.battle_view
	expect(view != null and view.cpu == 1 and view.battle.checksum() == mark, "the match goes on exactly where it stopped, against the same computer")
	view.end_turn(); await rest(0.3)
	var late := Time.get_ticks_msec() + 25000
	while (view.busy or not view.my_turn()) and not view.over and Time.get_ticks_msec() < late: await process_frame
	expect(view.battle.turn == 2 and view.my_turn(), "and the computer plays on"); await shot("resumed")
	# Fallen beetles and bridges survive the trip as well.
	var b := view.battle
	var water: Vector2i = b.cells.keys().filter(func(c): return b.is_water(c) and b.at(c) == null)[0]
	var cap: BugUnit = b.units.filter(func(u): return u.kind == "cap" and u.alive)[0]
	cap.pos = water; cap.alive = false; b.cells[water].bridge = true
	b.team(1)[0].alive = false
	app.keep_match({"biome": view.biome, "seed": 7}); mark = b.checksum()
	app.resume_match(); await calm(); view = app.battle_view
	expect(view.battle.checksum() == mark and view.node_of(cap.id) != null and view.battle.team(1).size() == 2, "a bridge and a fallen beetle are kept")
	view.battle.crown(0); view.finished.emit(view.battle); await calm()
	expect(app.scene is DuelScreen and app.saved_match().is_empty(), "a finished match is forgotten")
	FileAccess.open(app.MATCH, FileAccess.WRITE).store_string("nonsense nonsense nonsense")
	expect(app.saved_match().is_empty(), "a damaged file is ignored")
	app.forget_match()
	print("KEEP PASS" if bad == 0 else "KEEP FAILED %d" % bad)
	quit(bad)
