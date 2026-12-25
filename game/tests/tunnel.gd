extends SceneTree
## Whoever takes a burrow is never seen between its two mouths; saves a strip of frames.
## DIR=/out Godot --path . -s res://game/tests/tunnel.gd
const A := Vector2i(-2, 0)
const B := Vector2i(3, 0)
var bad := 0
func _initialize() -> void:
	OS.set_environment("BUGBANG_TEST", "1")
	go.call_deferred()
func _process(delta: float) -> bool:
	if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false, delta)
	return false
func expect(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: bad += 1
func go() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, true)
	root.size = Vector2i(1600, 900)
	var app = load("res://game/main.tscn").instantiate()
	root.add_child(app)
	app.settings.coached_duel = true
	while app.scene == null: await process_frame
	await create_timer(0.8).timeout
	for how in ["walk", "shove", "wings"]:
		var b := LevelGen.duel("yard", 7, ["ladybird" if how == "wings" else "rhino", "stag", "dung"], ["scout", "stag", "bombardier"])
		for cell in b.cells: b.cells[cell].merge({"t": "dirt", "h": 0, "fire": 0}, true)
		b.units = b.units.filter(func(u): return u.team != BugUnit.PROP or u.kind == "cocoon")
		for mouth in [A, B]: b.cells[mouth].t = "burrow"
		var spots: Array = b.cells.keys().filter(func(c): return absi(c.y) >= 3 and b.at(c) == null)
		for unit in b.team(0) + b.team(1): unit.pos = spots.pop_back()
		var hero := b.team(0)[0]; var foe := b.team(1)[0]
		var mover := foe if how == "shove" else hero
		hero.pos = A - Vector2i(2 if how == "shove" else 1, 0)
		if how == "shove": foe.pos = A - Vector2i(1, 0)
		b.ap = Defs.AP
		app.show_duel({"battle": b, "biome": "yard", "seed": 5})
		await create_timer(3.4).timeout
		var view: BattleView = app.battle_view
		view.select(hero); view.tempo = 0.4; view.hud.visible = false
		view.stage.look_from(view.ground(Vector2i(0, 0)) + Vector3(0.8, 0.2, 0.5), 14.0, view.stage.pitch_target, view.stage.orbit_target, true)
		var node := view.node_of(mover.id)
		if how == "shove": view.issue({"t": "skill", "id": hero.id, "skill": "horn", "at": foe.pos, "drop": Vector2i(99, 99)})
		else: view.issue({"t": "move", "id": hero.id, "to": B + Vector2i(1, 0)})
		var strip := Image.create(1920, 1020, false, Image.FORMAT_RGB8)
		var clock := Time.get_ticks_msec(); var shots := 0; var stray := 0; var frames := 0; var hidden := 0
		while view.busy and Time.get_ticks_msec() < clock + 15000:
			await process_frame
			frames += 1
			var x := node.position.x
			if not node.visible: hidden += 1
			elif x > view.ground(A).x + 0.9 and x < view.ground(B).x - 0.9: stray += 1
			if shots < 12 and Time.get_ticks_msec() - clock > 150 + shots * 260:
				RenderingServer.force_draw(false)
				var frame := root.get_texture().get_image()
				frame.resize(480, 340); frame.convert(Image.FORMAT_RGB8)
				strip.blit_rect(frame, Rect2i(0, 0, 480, 340), Vector2i(shots % 4 * 480, shots / 4 * 340))
				shots += 1
		if OS.get_environment("DIR") != "": strip.save_jpg("%s/tunnel_%s.jpg" % [OS.get_environment("DIR"), how], 0.9)
		await create_timer(0.3).timeout
		expect(frames > 20 and hidden > 0 and stray == 0, "%s goes underground (%d of %d frames above the board)" % [how, stray, frames])
		expect(node.visible and node.scale.is_equal_approx(Vector3.ONE) and node.position.distance_to(view.ground(mover.pos)) < 0.05 and mover.pos.x >= B.x, "%s comes out whole at %s" % [how, mover.pos])
	print("TUNNEL PASS" if bad == 0 else "TUNNEL FAILED %d" % bad)
	quit(bad)
