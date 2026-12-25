extends SceneTree
## How fast the game is: start, opening a battle and frames, with the costly effects switched off one by one.
## WIDE=1 for only the frames as they are. Godot --path . -s res://game/tests/speed.gd
var app
func _initialize() -> void:
	OS.set_environment("BUGBANG_TEST", "1")
	run.call_deferred()
	create_timer(75.0, true, false, true).timeout.connect(func(): print("took too long"); quit(1))
func frames(label: String, count := 90) -> void:
	for i in 12: await process_frame
	var view := root.get_viewport_rid()
	var began := Time.get_ticks_usec(); var gpu := 0.0; var cpu := 0.0; var logic := 0.0
	for i in count:
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(view)
		logic += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	print("%-26s %5.2f ms a frame   gpu %5.2f  render cpu %4.2f  process %5.2f" % [label, (Time.get_ticks_usec() - began) / 1000.0 / count, gpu / count, cpu / count, logic / count])
func calm() -> void:
	while app.scene == null or app.swapping or app.curtain.color.a > 0.0: await process_frame
func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var began := Time.get_ticks_msec()
	app = load("res://game/main.tscn").instantiate()
	root.add_child(app)
	while app.scene == null: await process_frame
	print("start %d ms" % (Time.get_ticks_msec() - began))
	await calm(); app.settings.merge({"coached": true, "coached_duel": true}, true)
	print("window ", root.size, " scale ", DisplayServer.screen_get_scale())
	await frames("menu")
	for i in 2:
		began = Time.get_ticks_msec()
		var terrain := BoardTerrain.new(); root.add_child(terrain)
		terrain.build(LevelGen.build("yard", 1, "battle", 77 + i), "yard", 5)
		print("terrain %d ms" % (Time.get_ticks_msec() - began)); terrain.queue_free()
	app.cpu = -1; app.picks = [["rhino", "stag", "dung"], ["scout", "click", "diver"]]
	var setup := {"battle": LevelGen.duel("yard", 5, ["rhino", "stag", "dung"], ["scout", "click", "diver"]), "biome": "yard", "seed": 5}
	began = Time.get_ticks_msec(); app.show_duel(setup)
	await process_frame
	while app.swapping: await process_frame
	print("battle opens in %d ms" % (Time.get_ticks_msec() - began)); await calm()
	var v: BattleView = app.battle_view; v.auto = true
	await create_timer(1.5).timeout
	await frames("battle", 180)
	print("draw calls %d, primitives %d k, video memory %d MB" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576])
	if OS.has_environment("WIDE"): quit(); return
	var cell: Vector2i = v.routes.keys()[0]
	began = Time.get_ticks_usec()
	for i in 20: v.show_preview(v.routes.keys()[i % v.routes.size()])
	print("hover %.2f ms" % ((Time.get_ticks_usec() - began) / 20000.0)); v.show_preview(Vector2i(99, 99))
	var env: Environment = v.stage.environment
	env.ssao_enabled = false; await frames("without ssao"); env.ssao_enabled = true
	env.glow_enabled = false; await frames("without glow"); env.glow_enabled = true
	v.stage.attributes.dof_blur_far_enabled = false; v.stage.attributes.dof_blur_near_enabled = false; await frames("without depth of field"); v.stage.attributes.dof_blur_far_enabled = true; v.stage.attributes.dof_blur_near_enabled = true
	v.stage.sun.shadow_enabled = false; await frames("without shadows"); v.stage.sun.shadow_enabled = true
	root.msaa_3d = Viewport.MSAA_2X; await frames("msaa 2x"); root.msaa_3d = Viewport.MSAA_4X
	v.hud.visible = false; await frames("without hud"); v.hud.visible = true
	v.terrain.visible = false; await frames("without terrain"); v.terrain.visible = true
	for n in v.views.values(): n.visible = false
	await frames("without creatures")
	quit()
