extends SceneTree
## Plays the start of a run with real mouse and keyboard events only.
## Godot --path . -s res://game/tests/clicks.gd   (DIR=/out saves screenshots)
var app
var bad := 0
var keep := ""
var out := OS.get_environment("DIR")
func _initialize() -> void:
	OS.set_environment("BUGBANG_TEST", "1")   # before anything touches user://
	call_deferred("run")
func expect(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: bad += 1
func rest(sec: float) -> void: await create_timer(sec, true, false, true).timeout
func shot(label: String) -> void:
	if out == "": return
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, label], 0.88)
func click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var hand := DisplayServer.mouse_get_position()
	var real := root.get_final_transform() * at
	var move := InputEventMouseMotion.new()
	move.position = real; move.global_position = real
	# One go, so that a hand on the real mouse cannot get in between.
	root.push_input(move)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button; event.pressed = down
		event.position = real; event.global_position = real
		root.push_input(event)
	await process_frame
	await process_frame
	if DisplayServer.mouse_get_position() != hand: print("note  the real mouse moved during a click")
func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code; event.keycode = code; event.pressed = down
		root.push_input(event)
		await process_frame
func chip(caption: String) -> Chip:
	for node in root.find_children("*", "", true, false):
		if node is Chip and node.is_visible_in_tree() and (node.caption == caption or node.sub == caption): return node
	return null
func press(caption: String) -> void:
	var c := chip(caption)
	expect(c != null, "button '%s' exists" % caption)
	if c != null: await click(c.get_global_rect().get_center())
func arrive(type) -> bool:
	var late := Time.get_ticks_msec() + 8000   # real time: a covered window runs far more frames
	var began := Time.get_ticks_msec()
	var frames := 0
	var longest := 0
	var last := began
	while Time.get_ticks_msec() < late:
		if is_instance_valid(app.scene) and is_instance_of(app.scene, type) and app.curtain.color.a <= 0.0: return true
		await process_frame
		frames += 1
		longest = maxi(longest, Time.get_ticks_msec() - last); last = Time.get_ticks_msec()
	print("note  waited %d ms, %d frames, longest %d ms, curtain %.2f, swapping %s, scene %s, focused %s" % [last - began, frames, longest, app.curtain.color.a, app.swapping, app.scene, DisplayServer.window_is_focused()])
	return false
func settle(view: BattleView) -> void:
	var late := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < late:
		if not view.busy or view.over: return
		await process_frame
func point(view: BattleView, cell: Vector2i) -> Vector2: return view.hud.project(view.ground(cell))
func run() -> void:
	keep = FileAccess.get_file_as_string(Run.SAVE) if FileAccess.file_exists(Run.SAVE) else ""
	app = load("res://game/main.tscn").instantiate()
	# The person at this computer keeps their mouse; the test brings its own.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, true)
	root.add_child(app)
	expect(await arrive(MenuScreen), "menu opens")
	app.settings.coached = true
	app.settings.tempo = 1.0
	await press("Nová výprava")
	expect(await arrive(TeamScreen), "team screen opens")
	await rest(0.1)
	var team = app.scene
	await click(team.cards["stag"].get_center()); await click(team.cards["scout"].get_center())
	expect("scout" in team.picked and "stag" not in team.picked, "cards can be swapped by clicking")
	await press("Vyrazit")
	expect(await arrive(MapScreen), "map opens")
	await rest(0.1)
	await click(app.scene.spots[0])
	expect(await arrive(BattleView), "battle opens")
	await rest(1.6)
	var view: BattleView = app.battle_view
	var start: Vector2i = view.selected.pos
	var ap := view.battle.ap
	var goal := start
	# The map is random and may have no two-point cell in the clear, or hide it behind a hill:
	# take the visible one nearest to that.
	var best := 99
	for cell in view.routes:
		var off := absi(view.routes[cell].cost - 2)
		if cell != start and off < best and Rect2(320, 220, 1200, 600).has_point(point(view, cell)) and view.cell_under(point(view, cell)) == cell: goal = cell; best = off
	expect(goal != start, "some gold cell is in plain sight")
	var aimed := point(view, goal)
	var glide := InputEventMouseMotion.new()
	glide.position = root.get_final_transform() * aimed; glide.global_position = glide.position
	root.push_input(glide)
	expect(view.preview != null, "hovering a gold cell shows a preview")
	# Sap or a burrow on the way may end the walk elsewhere; the preview must say so.
	var promised: Vector2i = view.preview.unit_by_id(view.selected.id).pos if view.preview != null else goal
	var note := "goal %s %s, under the mouse %s, path %s" % [goal, view.battle.cells[goal].t, view.cell_under(aimed), view.routes[goal].path.map(func(c): return view.battle.cells[c].t)]
	await click(aimed); await rest(0.2); await settle(view)
	expect(view.selected.pos == promised and view.battle.ap < ap, "the walk ends where the preview promised (%s; ended %s)" % [note, view.selected.pos])
	await key(KEY_Z); await rest(0.2)
	expect(view.battle.ap == ap and view.selected.pos == start, "Z takes the move back")
	await key(KEY_3); await rest(0.1)
	expect(view.skill == "brace", "key 3 picks the third skill")
	await click(point(view, view.selected.pos)); await rest(0.3); await settle(view)
	expect(view.selected.braced, "clicking confirms the skill")
	await key(KEY_TAB)
	await key(KEY_2); var picked := view.skill
	await click(Vector2(900, 500), MOUSE_BUTTON_RIGHT)
	expect(view.skill == "", "right click cancels (%s)" % picked)
	await key(KEY_ESCAPE); await rest(0.1)
	expect(app.overlay != null, "Esc opens the pause menu"); await shot("pause_battle")
	await key(KEY_ESCAPE); await rest(0.1)
	expect(app.overlay == null and not view.paused, "Esc closes it again")
	await press("Konec tahu"); await rest(0.3); await settle(view)
	expect(view.battle.turn == 2, "end turn plays the enemy phase"); await shot("turn2")
	view.battle.outcome = "win"
	view.finished.emit(view.battle)
	expect(await arrive(WorkshopScreen), "reward opens after a win"); await rest(0.2); await shot("reward")
	var shop = app.scene
	var before: int = app.run.heroes.reduce(func(sum, h): return sum + h.parts.size(), 0)
	await click(shop.part_rects[shop.offers[0]].get_center()); await rest(0.6); await shot("reward_taken")
	expect(app.run.heroes.reduce(func(sum, h): return sum + h.parts.size(), 0) == before + 1, "clicking a part equips it")
	await press("Na mapu")
	expect(await arrive(MapScreen), "back on the map"); await rest(0.2)
	expect(app.run.options().size() == 2, "the route branches"); await shot("map1")
	await press("Menu")
	expect(await arrive(MenuScreen), "menu again"); await rest(0.2); await shot("menu_saved")
	await press("Pokračovat ve výpravě")
	expect(await arrive(MapScreen) and app.run.current == 0, "the saved run continues")
	if keep != "": FileAccess.open(Run.SAVE, FileAccess.WRITE).store_string(keep)
	else: Run.forget()
	print("CLICKS PASS" if bad == 0 else "CLICKS FAILED %d" % bad)
	quit(bad)
