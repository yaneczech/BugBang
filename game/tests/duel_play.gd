extends SceneTree
## Plays a whole duel through the real app.
## ROLE=hotseat|host|guest|cpu LEVEL=0..2 (of the computer) DIR=/out Godot --path . -s res://game/tests/duel_play.gd
## host and guest are two processes on one computer.
const Greedy := preload("res://game/tests/greedy.gd")
var app
var out := OS.get_environment("DIR")
var role := OS.get_environment("ROLE")
var bad := 0
func _initialize() -> void:
	OS.set_environment("BUGBANG_TEST", "1")   # before anything touches user://
	call_deferred("run")
func expect(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", role, " ", what)
	if not ok: bad += 1
func rest(sec: float) -> void: await create_timer(sec, true, false, true).timeout
func shot(label: String) -> void:
	if out == "": return
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [out, role, label], 0.88)
func arrive(type) -> bool:
	var late := Time.get_ticks_msec() + 14000
	while Time.get_ticks_msec() < late:
		if is_instance_valid(app.scene) and is_instance_of(app.scene, type) and app.curtain.color.a <= 0.0 and not app.swapping: return true
		await process_frame
	return false
func run() -> void:
	app = load("res://game/main.tscn").instantiate()
	# The person at this computer keeps their mouse; the test brings its own.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, true)
	root.add_child(app)
	app.settings.coached_duel = OS.get_environment("COACH") == ""
	app.settings.tempo = 1.0
	expect(await arrive(MenuScreen), "menu"); await shot("menu")
	if role == "hotseat":
		app.scene.duel.emit()
		for who in 2:
			await rest(0.8)
			expect(await arrive(TeamScreen) and app.scene.who == who, "player %d picks" % (who + 1))
			await rest(0.2); await shot("pick%d" % who)
			app.scene.chosen.emit(["dung", "diver", "click"] if who == 0 else ["ladybird", "scout", "bombardier"])
	elif role == "cpu":
		app.scene.rival.emit()
		expect(await arrive(TeamScreen), "team against the computer"); await rest(0.3)
		var level := int(OS.get_environment("LEVEL"))
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT; tap.pressed = true
		tap.position = app.scene.level_spots[level].get_center()
		app.scene._gui_input(tap)
		expect(app.scene.level == level, "level can be clicked"); await rest(0.2); await shot("pick")
		app.scene.chosen.emit(["dung", "diver", "ladybird"])
	else:
		app.scene.online.emit()
		expect(await arrive(LobbyScreen), "lobby"); await rest(0.3); await shot("lobby")
		if role == "host": app.scene.open()
		else:
			await rest(1.0)
			app.scene.address.text = "127.0.0.1"
			app.scene.join()
		await rest(0.2); await shot("waiting")
		expect(await arrive(TeamScreen), "connected"); await shot("pick")
		if role == "guest": await rest(0.7)
		app.scene.chosen.emit(["dung", "diver", "ladybird"] if role == "host" else ["click", "ladybird", "diver"])
	expect(await arrive(BattleView), "board opens")
	var view: BattleView = app.battle_view
	await rest(1.2); await shot("board")
	view.auto = true; view.pace = 0.35
	var late := Time.get_ticks_msec() + (42000 if out == "" else 34000)
	var acts := 0
	var waited := 0           # longest wait for the computer without a move, ms
	var quiet := Time.get_ticks_msec()
	var undone := false
	while not view.over and Time.get_ticks_msec() < late and is_instance_valid(view):
		await process_frame
		if view.busy or view.my_turn(): quiet = Time.get_ticks_msec()
		else: waited = maxi(waited, Time.get_ticks_msec() - quiet)
		if view.busy or not view.my_turn() or view.over: continue
		if acts == 6 and role != "guest": view.pace = 1.0; await shot("mid"); view.pace = 0.35
		var c: Dictionary = Greedy.think(view.battle)
		if c.is_empty(): view.end_turn()
		else:
			view.select(view.battle.unit_by_id(c.id))
			if acts == 7: view.choose_skill(c.get("skill", "")); view.show_preview(c.get("at", c.get("to"))); await shot("preview"); view.skill = ""
			view.issue(c)
			if c.t == "move" and not undone:
				undone = true
				while view.busy: await process_frame
				var there := view.battle.checksum()
				view.undo()
				expect(view.battle.checksum() != there, "a step can be taken back")
				view.issue({"t": "move", "id": c.id, "to": c.to})
		acts += 1
	expect(is_instance_valid(view) and view.over, "duel is finished")
	if is_instance_valid(view): print("END ", role, " winner ", view.battle.winner, " round ", view.battle.turn, " sum ", view.battle.checksum())
	expect(await arrive(DuelScreen), "result opens"); await rest(0.3); await shot("result")
	if role == "cpu":
		expect(waited < 4000, "the computer does not stall (%d ms)" % waited)
		app.scene.again.emit(); await rest(0.3)
		expect(await arrive(TeamScreen) and app.scene.levels == Defs.RIVALS, "a rematch starts with the choice of level")
	if role == "host": app.scene.done.emit(); await rest(1.0)
	if role == "guest":
		await rest(2.0)
		expect(app.link == null and app.scene is DuelScreen and app.scene.note != "", "guest learns that the host left"); await shot("left")
	print("PLAY %s %s" % [role, "PASS" if bad == 0 else "FAILED"])
	quit(bad)
