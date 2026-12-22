extends SceneTree
## Drives the real app with synthetic input and saves screenshots.
## DIR=/out Godot --path . -s res://game/tests/tour.gd
var app
var out := OS.get_environment("DIR")
func _initialize() -> void:
	OS.set_environment("BUGBANG_TEST", "1")   # before anything touches user://
	call_deferred("run")
func shot(label: String) -> void:
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, label], 0.88)
func rest(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout
func run() -> void:
	var parts := OS.get_environment("STEPS").split(",", false)
	app = load("res://game/main.tscn").instantiate()
	root.add_child(app)
	while app.scene == null: await process_frame
	app.settings.coached = "coach" not in parts
	await rest(0.6)
	while app.curtain.color.a > 0.0: await process_frame
	await rest(0.4)
	if "menu" in parts:
		await shot("menu")
		app.show_pause(true); await rest(0.3); await shot("pause"); app.overlay.closed.emit()
		app.show_team(); await rest(1.2); await shot("team")
	app.run = Run.start(["rhino", "stag", "bombardier"], int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 31, int(OS.get_environment("HARD")) if OS.has_environment("HARD") else 1)
	if OS.has_environment("BIOME"):
		for node in app.run.nodes: node.biome = OS.get_environment("BIOME")
	if "map" in parts:
		app.show_map(); await rest(1.2); await shot("map0")
		app.run.current = 0
		app.show_workshop(true); await rest(1.2)
		app.scene.take(app.scene.offers[0]); await rest(0.4); await shot("workshop")
		app.run.finished = "win"
		var b := Battle.new(); b.add_unit("cocoon", Vector2i.ZERO)
		app.show_result(b, "Divoká"); await rest(1.2); await shot("result")
	if "battle" in parts:
		var level := int(OS.get_environment("NODE")) if OS.has_environment("NODE") else 0
		app.run.current = level
		app.show_battle(); await rest(2.6)
		var view: BattleView = app.battle_view
		view.auto = true
		await shot("b0")
		var frames := Engine.get_frames_drawn(); var began := Time.get_ticks_msec()
		await rest(1.0)
		print("battle fps ", (Engine.get_frames_drawn() - frames) * 1000.0 / (Time.get_ticks_msec() - began))
		var n := 0
		for step in 7:
			var best: Array = []
			var value := -INF
			for hero in view.battle.team(BugUnit.PLAYER):
				for skill in Defs.HEROES[hero.kind].skills + [Defs.HEROES[hero.kind].ult]:
					if not view.battle.can_use(hero, skill): continue
					for target in view.battle.targets(hero, skill):
						for drop in (view.battle.grab_drops(hero, target) if skill == "grab" else [Vector2i(99, 99)]):
							var trial := view.battle.clone()
							trial.use_skill(trial.unit_by_id(hero.id), skill, target, drop)
							var score := 0.0
							for unit in trial.units: score += (-unit.hp - (6 if unit.alive else 0)) if unit.team == BugUnit.ENEMY else (unit.hp if unit.team == BugUnit.PLAYER or unit.kind == "cocoon" else 0) * 3
							if score > value: value = score; best = [hero, skill, target, drop]
			if best.is_empty() or step in [2, 5]:
				view.end_turn()
				await rest(0.9); await shot("b%d_enemy" % step)
			else:
				view.select(best[0]); view.choose_skill(best[1])
				if best[1] == "grab": view.victim = best[2]; view.show_preview(best[3])
				else: view.show_preview(best[2])
				await rest(0.25); await shot("b%d_preview" % step)
				if best[1] == "grab": view.commit(best[2], best[3])
				else: view.commit(best[2])
				await rest(0.48); await shot("b%d_act" % step)
			while view.busy and not view.over: await process_frame
			if view.over: break
			await rest(0.3)
			n += 1
		await shot("b_end")
	print("TOUR DONE")
	quit()
