class_name Portraits
extends Node
## Renders every creature once into a small transparent texture.

static var cache := {}

static func of(kind: String, side := 0) -> Texture2D:
	return cache.get("%s%d" % [kind, side if Defs.HEROES.has(kind) else 0])

func build() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 720)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	light_up(viewport)
	var camera := Camera3D.new()
	camera.fov = 21
	viewport.add_child(camera)
	var list := BugActor.PAINT.keys().map(func(k): return [k, 0]) + Defs.HEROES.keys().map(func(k): return [k, 1])
	for entry in list:
		var kind: String = entry[0]
		var label := "%s%d" % entry
		if cache.has(label): continue
		var bug := BugActor.new()
		viewport.add_child(bug)
		bug.setup(kind, entry[1])
		bug.yaw = -0.72 if entry[1] == 0 else PI + 0.72    # the second player faces left
		bug.yaw_target = bug.yaw
		bug.plant_all()
		var tall := 0.85 if kind == "mantis" else (0.80 if kind == "wasp" else (0.48 if kind == "rhino" else 0.42 if kind == "ladybird" else 0.32))
		camera.look_at_from_position(Vector3(0.15 if entry[1] == 0 else -0.15, tall + 1.7, 5.4 if kind != "mantis" else 6.4), Vector3(0.08 if entry[1] == 0 else -0.08, tall, 0))
		if kind == "stag": camera.position += Vector3(0.14 if entry[1] == 0 else -0.14, 0.12, 0.55)
		for i in 3: await get_tree().process_frame
		# Not frame_post_draw: a covered window draws nothing and the start would wait for ever.
		RenderingServer.force_draw(false)
		var shot := viewport.get_texture().get_image()
		shot.generate_mipmaps()      # badges are drawn at a tenth of this size
		cache[label] = ImageTexture.create_from_image(shot)
		bug.queue_free()
	viewport.queue_free()

static func light_up(parent: Node) -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9c0a8")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	world.environment = env
	parent.add_child(world)
	for setup in [[Vector3(-46, -38, 0), Color("fff0d2"), 2.2], [Vector3(-20, 130, 0), Color("9cc9d8"), 0.9]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = setup[0]
		sun.light_color = setup[1]
		sun.light_energy = setup[2]
		parent.add_child(sun)
