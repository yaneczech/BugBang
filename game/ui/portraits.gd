class_name Portraits
extends Node
## Renders every creature once into a small transparent texture.

static var cache := {}

static func of(kind: String, side := 0) -> Texture2D:
	return cache.get("%s%d" % [kind, side if Defs.HEROES.has(kind) else 0])

## Several stand model at once, each in a studio of its own, so the start waits for few frames.
const STUDIOS := 7

func build() -> void:
	var list := (BugActor.PAINT.keys().map(func(k): return [k, 0]) + Defs.HEROES.keys().map(func(k): return [k, 1])).filter(func(e): return not cache.has("%s%d" % e))
	var studios: Array = []
	for i in mini(STUDIOS, list.size()):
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
		studios.append([viewport, camera])
	for first in range(0, list.size(), STUDIOS):
		var group := list.slice(first, first + STUDIOS)
		var bugs := range(group.size()).map(func(i): return pose(studios[i][0], studios[i][1], group[i][0], group[i][1]))
		for i in 3: await get_tree().process_frame
		# Not frame_post_draw: a covered window draws nothing and the start would wait for ever.
		RenderingServer.force_draw(false)
		for i in group.size():
			var shot: Image = studios[i][0].get_texture().get_image()
			shot.generate_mipmaps()      # badges are drawn at a tenth of this size
			cache["%s%d" % group[i]] = ImageTexture.create_from_image(shot)
			bugs[i].free()
	for studio in studios: studio[0].queue_free()

func pose(viewport: SubViewport, camera: Camera3D, kind: String, side: int) -> BugActor:
	var bug := BugActor.new()
	viewport.add_child(bug)
	bug.setup(kind, side)
	bug.yaw = -0.72 if side == 0 else PI + 0.72    # the second player faces left
	bug.yaw_target = bug.yaw
	bug.plant_all()
	var tall := 0.85 if kind == "mantis" else (0.80 if kind == "wasp" else (0.48 if kind == "rhino" else 0.42 if kind == "ladybird" else 0.32))
	camera.look_at_from_position(Vector3(0.15 if side == 0 else -0.15, tall + 1.7, 5.4 if kind != "mantis" else 6.4), Vector3(0.08 if side == 0 else -0.08, tall, 0))
	if kind == "stag": camera.position += Vector3(0.14 if side == 0 else -0.14, 0.12, 0.55)
	return bug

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
