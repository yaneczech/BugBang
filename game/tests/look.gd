extends SceneTree
## Visual check: OUT=/path.png MODE=lineup|board Godot --path . -s res://game/tests/look.gd
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	root.size = Vector2i(1920, 1080)
	root.msaa_3d = Viewport.MSAA_4X
	var stage := Stage.new()
	root.add_child(stage)
	var run_state := Run.start(["rhino", "stag", "bombardier"], int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 21)
	run_state.current = 3
	if OS.has_environment("BIOME"): stage.mood(OS.get_environment("BIOME"))
	if OS.has_environment("BIOME"): run_state.nodes[3].biome = OS.get_environment("BIOME")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var battle := run_state.make_battle()
	var terrain := BoardTerrain.new()
	root.add_child(terrain)
	var t := Time.get_ticks_msec()
	terrain.build(battle, run_state.nodes[3].biome, 5)
	print("terrain ms ", Time.get_ticks_msec() - t)
	if OS.get_environment("MODE") == "heroes":
		# HALF=0|1 both liveries of two beetles, large.
		var kinds: Array = Defs.HEROES.keys().slice(int(OS.get_environment("HALF")) * 2, int(OS.get_environment("HALF")) * 2 + 2)
		for i in 4:
			var bug := BugActor.new()
			root.add_child(bug)
			bug.ground = func(_x, _z): return 3.0
			bug.position = Vector3((i % 2) * 2.4 - 1.2, 3.0, (i / 2) * 1.9 - 1.0)
			bug.setup(kinds[i / 2], i % 2)
			bug.yaw = -0.45 if i % 2 == 0 else PI + 0.45
			bug.yaw_target = bug.yaw
			bug.plant_all()
			if OS.has_environment("OPEN"): bug.elytra_target = 1.0; bug.winged = false
		var floor := MeshInstance3D.new(); floor.mesh = BoxMesh.new(); floor.mesh.size = Vector3(12, 0.1, 9); floor.position.y = 2.95
		var skin := StandardMaterial3D.new(); skin.albedo_color = Color("9a8a70"); skin.roughness = 0.9; floor.material_override = skin
		root.add_child(floor)
		stage.look_from(Vector3(0, 3.35, 0), 6.2, 44, 0, true)
		stage.camera.attributes = null
	elif OS.get_environment("MODE") == "lineup":
		var index := 0
		for kind in BugActor.PAINT:
			var bug := BugActor.new()
			root.add_child(bug)
			bug.ground = func(_x, _z): return 3.0
			bug.position = Vector3((index % 5) * 2.1 - 4.2, 3.0, (index / 5) * 2.0 - 2.0)
			bug.setup(kind)
			bug.yaw = -0.7; bug.yaw_target = -0.7
			bug.plant_all()
			index += 1
		var slab := MeshInstance3D.new(); slab.mesh = BoxMesh.new(); slab.mesh.size = Vector3(12, 0.1, 9); slab.position.y = 2.95
		var m := StandardMaterial3D.new(); m.albedo_texture = BoardTerrain.load_texture("soil"); m.uv1_scale = Vector3(6, 4, 1); slab.material_override = m
		root.add_child(slab)
		stage.look_from(Vector3(0, 3.3, 0), 13.0, 36, 0, true)
	else:
		for unit in battle.units:
			var node: Node3D
			var at := Hex.to_world(unit.pos)
			if unit.team == BugUnit.PROP:
				node = Props.new()
				root.add_child(node)
				node.setup(unit.kind)
			else:
				node = BugActor.new()
				root.add_child(node)
				node.ground = terrain.stand_height
				node.setup(unit.kind)
			node.position = Vector3(at.x, terrain.stand_height(at.x, at.y), at.y)
			if node is BugActor:
				node.face(unit.dir, true)
				node.plant_all()
		var hero := battle.team(BugUnit.PLAYER)[0]
		terrain.mark(battle.reachable(hero, 4).keys(), 0)
		for foe in battle.team(BugUnit.ENEMY): terrain.mark(battle.intent_cells(foe), 2)
		terrain.push_overlay()
		if OS.has_environment("CLOSE"): stage.look_from(Vector3(float(OS.get_environment("CLOSE")), 0.6, 0), 8, 35, 15, true)
	for toggle in OS.get_environment("OFF").split(",", false):
		if toggle == "msaa": root.msaa_3d = Viewport.MSAA_DISABLED
		elif toggle == "dof": stage.camera.attributes = null
		elif toggle == "shadow": stage.sun.shadow_enabled = false
		else: stage.environment.set(toggle, false)
	if OS.get_environment("MODE") == "close":
		stage.look_from(root.get_children().filter(func(n): return n is BugActor and n.kind == OS.get_environment("KIND"))[0].position + Vector3(0, 0.4, 0), 6.0, 30, 25, true)
		stage.attributes.dof_blur_near_enabled = false
	for frame in 40: await process_frame
	root.get_texture().get_image().save_jpg(OS.get_environment("OUT"), 0.9)
	var began := Time.get_ticks_usec()
	for frame in 60: await process_frame
	print("frame ms ", (Time.get_ticks_usec() - began) / 60000.0)
	quit()
