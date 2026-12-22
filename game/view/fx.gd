class_name Fx
extends Node3D
## One-shot particles, decals and lights. Everything frees itself.

static var glow_texture: Texture2D
static var puff_texture: Texture2D

static func soft(hard := false) -> Texture2D:
	if glow_texture == null:
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		g.width = 64
		g.height = 64
		g.gradient = Gradient.new()
		g.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		g.gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		glow_texture = g
		var noise := FastNoiseLite.new()
		noise.frequency = 0.035
		var image := Image.create(96, 96, true, Image.FORMAT_RGBA8)
		for y in 96:
			for x in 96:
				var d := Vector2(x - 48, y - 48).length() / 48.0
				var a := clampf((1.0 - d) * 1.8 + noise.get_noise_2d(x * 1.5, y * 1.5) * 1.2 - 0.15, 0.0, 1.0)
				image.set_pixel(x, y, Color(1, 1, 1, a * clampf((1.0 - d) * 3.0, 0, 1)))
		image.generate_mipmaps()
		puff_texture = ImageTexture.create_from_image(image)
	return puff_texture if hard else glow_texture

static func dot_mesh(size: float, color: Color, additive := false, puff := false) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if additive else BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color
	m.albedo_texture = soft(puff)
	quad.material = m
	return quad

func burst(at: Vector3, options: Dictionary) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.one_shot = options.get("once", true)
	p.explosiveness = options.get("explosive", 0.95)
	p.amount = options.get("amount", 24)
	p.lifetime = options.get("life", 0.8)
	var m := ParticleProcessMaterial.new()
	m.direction = options.get("dir", Vector3.UP)
	m.spread = options.get("spread", 60.0)
	m.initial_velocity_min = options.get("speed", 3.0) * 0.35
	m.initial_velocity_max = options.get("speed", 3.0)
	m.gravity = options.get("gravity", Vector3(0, -9, 0))
	m.damping_min = options.get("damp", 0.0)
	m.damping_max = options.get("damp", 0.0) * 1.5
	m.scale_min = 0.45
	m.scale_max = 1.25
	m.angle_min = 0.0
	m.angle_max = 360.0
	if options.has("turn"): m.particle_flag_rotate_y = true      # solid bits lie every which way
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = options.get("radius", 0.15)
	var curve := CurveTexture.new()
	curve.curve = Curve.new()
	var grow: float = options.get("grow", 0.0)
	curve.curve.max_value = 4.0
	curve.curve.add_point(Vector2(0, 1.0 if grow == 0.0 else 0.35))
	curve.curve.add_point(Vector2(1, 0.0 if grow == 0.0 else grow))
	m.scale_curve = curve
	var ramp := GradientTexture1D.new()
	ramp.gradient = Gradient.new()
	var color: Color = options.get("color", Color.WHITE)
	var color_end: Color = options.get("end", Color(color, 0.0))
	ramp.gradient.colors = PackedColorArray([color, color, color_end])
	ramp.gradient.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	m.color_ramp = ramp
	p.process_material = m
	if options.has("mesh"):
		p.draw_pass_1 = options.mesh
	else:
		p.draw_pass_1 = dot_mesh(options.get("size", 0.2), Color.WHITE, options.get("add", false), options.get("puff", false))
	p.position = at
	add_child(p)
	p.emitting = true
	if p.one_shot:
		get_tree().create_timer(p.lifetime * 2.0 + 0.3).timeout.connect(p.queue_free)
	return p

func light(at: Vector3, color: Color, energy: float, reach: float, time: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.position = at
	add_child(l)
	var tween := create_tween()
	tween.tween_property(l, "light_energy", 0.0, time).set_ease(Tween.EASE_OUT)
	tween.tween_callback(l.queue_free)

func wave(at: Vector3, color: Color, reach: float, time := 0.4) -> void:
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.90
	mesh.outer_radius = 1.0
	mesh.rings = 48
	mesh.ring_segments = 6
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = color
	mesh.material = m
	ring.mesh = mesh
	ring.position = at + Vector3(0, 0.15, 0)
	ring.scale = Vector3.ONE * 0.2
	add_child(ring)
	var tween := create_tween()
	tween.tween_property(ring, "scale", Vector3(reach, 0.3, reach), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(m, "albedo_color", Color(color, 0.0), time)
	tween.tween_callback(ring.queue_free)

func dust(at: Vector3, amount := 10, power := 1.0) -> void:
	burst(at + Vector3(0, 0.08, 0), {"amount": amount, "life": 0.9, "speed": 1.6 * power, "gravity": Vector3(0, 0.3, 0), "damp": 2.0,
		"spread": 85.0, "size": 0.42, "grow": 1.5, "puff": true, "color": Color(0.62, 0.47, 0.32, 0.45), "end": Color(0.5, 0.4, 0.3, 0.0), "radius": 0.25})
	burst(at + Vector3(0, 0.1, 0), {"amount": amount, "life": 0.7, "speed": 3.4 * power, "size": 0.075, "puff": true, "color": Color(0.26, 0.16, 0.09)})

func hit(at: Vector3, power := 1) -> void:
	burst(at, {"amount": 14 + power * 8, "life": 0.32, "speed": 6.0 + power, "gravity": Vector3.ZERO, "spread": 180.0, "size": 0.13, "add": true, "color": Color(1.0, 0.82, 0.42), "end": Color(1, 0.3, 0.05, 0), "damp": 6.0})
	light(at, Color(1, 0.8, 0.5), 3.5, 3.0, 0.18)

func explosion(at: Vector3, kind: String) -> void:
	if kind == "spore":
		burst(at + Vector3(0, 0.4, 0), {"amount": 70, "life": 1.7, "speed": 6.0, "gravity": Vector3(0, 0.5, 0), "damp": 6.5, "spread": 180.0,
			"size": 0.7, "grow": 1.7, "puff": true, "color": Color(0.86, 0.76, 0.50, 0.6), "end": Color(0.65, 0.55, 0.35, 0), "radius": 0.3})
		burst(at + Vector3(0, 0.5, 0), {"amount": 60, "life": 1.4, "speed": 7.0, "gravity": Vector3(0, -1.0, 0), "damp": 3.0, "spread": 180.0, "size": 0.06, "add": true, "color": Color(1.0, 0.85, 0.45)})
		wave(at, Color(1.0, 0.85, 0.5, 0.65), 2.4)
		light(at + Vector3(0, 0.8, 0), Color(1, 0.8, 0.45), 6, 5, 0.3)
	else:
		burst(at + Vector3(0, 0.3, 0), {"amount": 46, "life": 0.55, "speed": 7.0, "gravity": Vector3(0, 3, 0), "damp": 9.0, "spread": 180.0,
			"size": 0.85, "grow": 1.2, "puff": true, "add": true, "color": Color(1.0, 0.55, 0.14, 0.9), "end": Color(0.7, 0.08, 0.0, 0)})
		burst(at + Vector3(0, 0.5, 0), {"amount": 26, "life": 1.6, "speed": 3.2, "gravity": Vector3(0, 1.2, 0), "damp": 3.0, "spread": 100.0,
			"size": 0.8, "grow": 2.0, "puff": true, "color": Color(0.20, 0.16, 0.13, 0.55), "end": Color(0.2, 0.18, 0.16, 0), "radius": 0.4})
		burst(at + Vector3(0, 0.3, 0), {"amount": 40, "life": 0.9, "speed": 9.0, "spread": 80.0, "size": 0.08, "add": true, "color": Color(1.0, 0.7, 0.25)})
		wave(at, Color(1.0, 0.6, 0.2, 0.8), 2.7)
		light(at + Vector3(0, 0.8, 0), Color(1, 0.6, 0.25), 11, 7, 0.4)
	dust(at, 18, 1.6)

## Chips of paint from a beetle that did not survive an explosion.
func shards(at: Vector3, color: Color) -> void:
	for tone in [color, Color("15120f")]:
		var chip := BoxMesh.new()
		chip.size = Vector3(0.07, 0.015, 0.05)
		var m := StandardMaterial3D.new()
		m.albedo_color = tone
		m.roughness = 0.3
		chip.material = m
		burst(at, {"amount": 20, "life": 1.1, "speed": 6.0, "spread": 75.0, "mesh": chip, "radius": 0.25})

static func flat(color: Color, glow := 0.0, rough := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m

func solid(mesh: Mesh, m: Material, under: Node3D = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = m
	(under if under != null else self).add_child(node)
	return node

static func bead(radius: float, squash := 1.0) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0 * squash
	mesh.radial_segments = 20
	mesh.rings = 10
	return mesh

## A barbed hook on a thread. Flies out, bites, and stays on the prey while it is dragged in.
func tether(hunter: Node3D, prey: Node3D, flight: float, hold: float) -> void:
	var root := Node3D.new()
	add_child(root)
	var silk := flat(Color("f2ead6"), 0.35, 0.3)
	var beads: Array[MeshInstance3D] = []
	var piece := CylinderMesh.new()
	piece.top_radius = 0.026
	piece.bottom_radius = 0.026
	piece.height = 1.0
	piece.radial_segments = 8
	for i in 14: beads.append(solid(piece, silk, root))
	var hook := Node3D.new()
	root.add_child(hook)
	var steel := flat(Color("e8b13a"), 0.25, 0.25)
	for barb in 3:
		var tip := CylinderMesh.new()
		tip.top_radius = 0.0
		tip.bottom_radius = 0.05
		tip.height = 0.34
		var claw := solid(tip, steel, hook)
		claw.basis = Basis(Vector3.RIGHT, barb * TAU / 3.0) * Basis(Vector3.BACK, PI * 0.5 + 0.62)
		claw.position = claw.basis.y * 0.10
	var up := Vector3(0, 0.42, 0)
	var pose := func(t: float):
		if not is_instance_valid(hunter) or not is_instance_valid(prey): return
		var from: Vector3 = hunter.position + up
		var goal: Vector3 = prey.position + up
		from += (goal - from).normalized() * 0.62
		var out := clampf(t / flight, 0.0, 1.0)
		var tip := from.lerp(goal, out)
		var way := (tip - from)
		if way.length() < 0.05: way = (goal - from).normalized() * 0.05
		var side := way.cross(Vector3.UP).normalized()
		# Loose while it flies, taut and humming once it has bitten.
		var slack := 0.20 * (1.0 - out) + 0.05 * exp(-maxf(0.0, t - flight) * 9.0)
		var last := from
		for i in beads.size():
			var k := float(i + 1) / beads.size()
			var at := from + way * k + (side * sin(k * 15.0 - t * 46.0) + Vector3.UP * cos(k * 11.0 - t * 38.0) * 0.6) * slack * sin(k * PI)
			var leg := at - last
			var y := leg if leg.length() > 0.001 else Vector3.UP * 0.001
			var x := y.normalized().cross(Vector3(0.3, 0.9, 0.2)).normalized()
			beads[i].transform = Transform3D(Basis(x, y, x.cross(y.normalized())), last + leg * 0.5)
			last = at
		hook.position = tip
		hook.basis = Basis(way.normalized(), Vector3.UP, way.normalized().cross(Vector3.UP).normalized()).orthonormalized() * Basis(Vector3.RIGHT, t * 9.0 * (1.0 - out))
	pose.call(0.0)
	var tween := create_tween()
	tween.tween_method(pose, 0.0, flight + hold, flight + hold)
	tween.tween_callback(root.queue_free)

## A wall of water rolling out over the three cells in front.
func surge(at: Vector3, way: Vector3, reach: float, time := 0.7) -> void:
	var profile := [Vector2(-0.62, 0.0), Vector2(-0.42, 0.20), Vector2(-0.24, 0.50), Vector2(-0.10, 0.80), Vector2(0.06, 0.98), Vector2(0.22, 0.96), Vector2(0.32, 0.80), Vector2(0.28, 0.62)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 40
	for i in steps + 1:
		var u := float(i) / steps
		var a := lerpf(-1.42, 1.42, u)
		var tall := pow(cos(a * 0.92), 0.55)
		for j in profile.size():
			var r: float = 1.0 + profile[j].x * tall
			tool.set_uv2(Vector2(a, profile[j].x * tall))
			tool.set_uv(Vector2(u, float(j) / (profile.size() - 1)))
			tool.add_vertex(Vector3(cos(a) * r, profile[j].y * tall, sin(a) * r))
	for i in steps:
		for j in profile.size() - 1:
			var k := i * profile.size() + j
			for n in [0, 1, profile.size(), 1, profile.size() + 1, profile.size()]: tool.add_index(k + n)
	tool.generate_normals()
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/shaders/fx_wave.gdshader")
	var wall := solid(tool.commit(), m)
	wall.position = at
	wall.custom_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 4, 10))
	wall.rotation.y = atan2(-way.z, way.x)
	var tween := create_tween()
	tween.tween_method(func(t: float):
		var size := lerpf(0.55, reach, 1.0 - pow(1.0 - t, 1.7))
		m.set_shader_parameter("radius", size)
		m.set_shader_parameter("tall", (0.35 + 0.75 * sin(minf(t * 1.6, 1.0) * PI * 0.5)) * (1.0 - smoothstep(0.55, 1.0, t) * 0.92))
		m.set_shader_parameter("fade", 1.0 - smoothstep(0.72, 1.0, t)), 0.0, 1.0, time)
	tween.tween_callback(wall.queue_free)
	for i in 7:
		var a := lerpf(-1.1, 1.1, i / 6.0)
		var out := way.rotated(Vector3.UP, a)
		burst(at + out * 0.8 + Vector3(0, 0.35, 0), {"amount": 16, "life": 0.75, "explosive": 0.6, "speed": 6.0, "dir": (out + Vector3(0, 0.75, 0)).normalized(), "spread": 24.0, "size": 0.11,
			"color": Color(0.86, 0.97, 1.0, 0.95), "radius": 0.2})
		burst(at + out * 1.1 + Vector3(0, 0.2, 0), {"amount": 5, "life": 0.9, "explosive": 0.5, "speed": 3.0, "dir": out, "spread": 30.0, "gravity": Vector3(0, 0.4, 0), "damp": 2.0,
			"size": 0.55, "grow": 1.8, "puff": true, "color": Color(0.80, 0.94, 0.98, 0.34), "end": Color(0.8, 0.95, 1.0, 0.0), "radius": 0.2})

## A mark that lies on the ground: 0 whirlpool, 1 cracks, 2 sticky puddle.
func mark(kind: int, at: Vector3, reach: float, color: Color, open: float, stay: float, close: float) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.0001
	disc.cap_bottom = false
	disc.radial_segments = 48
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/shaders/fx_ground.gdshader")
	m.render_priority = -1
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("seed", randf() * 10.0)
	m.set_shader_parameter("amount", 0.0)
	var node := solid(disc, m)
	node.position = at + Vector3(0, 0.05, 0)
	node.scale = Vector3(reach, 1, reach)
	var tween := create_tween()
	tween.tween_method(func(v: float): m.set_shader_parameter("amount", v), 0.0, 1.0, open).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_interval(stay)
	tween.tween_method(func(v: float): m.set_shader_parameter("fade", v), 1.0, 0.0, close)
	tween.tween_callback(node.queue_free)

func whirlpool(at: Vector3, reach: float, time: float) -> void:
	mark(0, at, reach, Color(0.10, 0.45, 0.58), 0.45, time - 1.0, 0.35)
	# Spray that circles and falls towards the middle.
	var ring := Node3D.new()
	ring.position = at
	add_child(ring)
	for i in 5:
		var arm := Node3D.new()
		arm.rotation.y = i * TAU / 5
		ring.add_child(arm)
		var spray := burst(Vector3.ZERO, {"once": false, "explosive": 0.0, "amount": 26, "life": 0.5, "speed": 1.8, "spread": 26.0, "gravity": Vector3(0, -5, 0), "size": 0.12, "color": Color(0.86, 0.97, 1.0, 0.9), "radius": 0.12})
		spray.reparent(arm, false)
		spray.position = Vector3(reach * 0.88, 0.1, 0)
		var pull := create_tween()
		pull.tween_property(spray, "position:x", 0.5, time * 0.85).set_ease(Tween.EASE_IN)
		pull.tween_callback(func(): spray.emitting = false)
	var tween := create_tween()
	tween.tween_property(ring, "rotation:y", TAU * 2.2, time)
	tween.tween_interval(0.5)
	tween.tween_callback(ring.queue_free)

## Lumps of soil thrown into the air.
func clods(at: Vector3, amount: int, power: float, color := Color("4a2c17")) -> void:
	for size in [0.16, 0.09]:
		var lump := bead(size * 0.5, 0.8)
		lump.radial_segments = 6
		lump.rings = 3
		lump.material = flat(color.darkened(0.25 if size < 0.1 else 0.0), 0.0, 1.0)
		burst(at + Vector3(0, 0.1, 0), {"amount": amount, "life": 1.0, "speed": power, "spread": 52.0, "mesh": lump, "radius": 0.35, "gravity": Vector3(0, -13, 0)})

func quake(at: Vector3, big: bool) -> void:
	mark(1, at, 2.7 if big else 1.55, Color("4a2c17"), 0.16, 1.1 if big else 0.6, 0.7)
	clods(at, 34 if big else 16, 8.5 if big else 6.0)
	if not big: return
	light(at + Vector3(0, 0.7, 0), Color(1.0, 0.72, 0.36), 8, 6, 0.3)
	for i in 6:      # the ground bursts open around the landing
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6 + 0.5)
		var place := at + out * 1.55
		get_tree().create_timer(0.05 + i % 2 * 0.05).timeout.connect(func():
			clods(place, 9, 6.5)
			dust(place, 6, 1.0))

## A trail that follows something flying.
func trail(node: Node3D, color: Color, time: float, size := 0.34, add := false) -> void:
	var smoke := burst(Vector3.ZERO, {"once": false, "explosive": 0.0, "amount": 90, "life": 0.45, "speed": 0.3, "gravity": Vector3.ZERO, "size": size, "puff": true, "add": add, "color": color, "end": Color(color, 0.0), "radius": 0.12})
	smoke.fixed_fps = 120    # at thirty steps a second a fast flight leaves separate puffs
	smoke.reparent(node, false)
	smoke.position = Vector3(0, 0.35, 0)
	var tween := smoke.create_tween()      # ends with the puffs when their carrier goes first
	tween.tween_interval(time)
	tween.tween_property(smoke, "emitting", false, 0.0)
	tween.tween_interval(0.6)
	tween.tween_callback(smoke.queue_free)

## The snap of a click beetle: a spark and a sharp ring.
func click(at: Vector3) -> void:
	burst(at, {"amount": 22, "life": 0.25, "speed": 9.0, "gravity": Vector3.ZERO, "spread": 180.0, "size": 0.12, "add": true, "color": Color(1.0, 0.95, 0.7), "damp": 14.0})
	wave(at, Color(1.0, 0.9, 0.55, 0.9), 1.5, 0.22)
	light(at, Color(1.0, 0.9, 0.6), 6, 4, 0.15)

## Drops of healing that hop from one beetle to another.
func balm(from: Vector3, to: Vector3, time: float) -> void:
	for i in 7:
		var drop_of := solid(bead(0.085), flat(Color(0.22, 0.85, 0.12), 0.7, 0.2))
		drop_of.position = from
		var side := Vector3(randf_range(-0.35, 0.35), randf_range(0.7, 1.3), randf_range(-0.35, 0.35))
		var tween := create_tween()
		tween.tween_interval(i * 0.03)
		tween.tween_method(func(t: float): drop_of.position = from.lerp(to, t) + side * sin(t * PI), 0.0, 1.0, time - 0.2)
		tween.tween_callback(drop_of.queue_free)

func cure(at: Vector3) -> void:
	var plus := QuadMesh.new()
	plus.size = Vector2(0.24, 0.24)
	var m := dot_mesh(0.24, Color.WHITE, true).material as StandardMaterial3D
	var image := Image.create(32, 32, true, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32: image.set_pixel(x, y, Color(1, 1, 1, 1.0 if (absi(x - 16) < 5 or absi(y - 16) < 5) and x > 2 and y > 2 and x < 30 and y < 30 else 0.0))
	image.generate_mipmaps()
	m.albedo_texture = ImageTexture.create_from_image(image)
	m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	plus.material = m
	var p := burst(at + Vector3(0, 0.3, 0), {"amount": 14, "life": 1.0, "explosive": 0.5, "speed": 1.9, "spread": 28.0, "gravity": Vector3(0, 0.6, 0), "damp": 1.0, "mesh": plus, "color": Color(0.45, 0.95, 0.22), "radius": 0.5})
	(p.process_material as ParticleProcessMaterial).angle_max = 0.0
	light(at + Vector3(0, 0.6, 0), Color(0.5, 1.0, 0.35), 3.5, 3.0, 0.5)

## Sticky orange blood in a high arc.
func blob(from: Vector3, to: Vector3, time: float) -> void:
	var m := flat(Color("f0880c"), 0.55, 0.08)
	for i in 5:
		var orb := solid(bead([0.17, 0.11, 0.09, 0.07, 0.05][i]), m)
		orb.position = from
		orb.visible = false
		var tween := create_tween()
		tween.tween_interval(i * 0.022)
		tween.tween_callback(orb.show)
		tween.tween_method(func(t: float):
			orb.position = from.lerp(to, t) + Vector3(0, sin(t * PI) * 0.85, 0)
			orb.scale = Vector3.ONE * (1.0 + 0.22 * sin(t * 40.0 + i)), 0.0, 1.0, time)
		tween.tween_callback(orb.queue_free)

func splat(at: Vector3) -> void:
	mark(2, at, 0.92, Color("d9760a"), 0.14, 1.3, 0.6)
	var drip := bead(0.06)
	drip.material = flat(Color("f0880c"), 0.4, 0.08)
	burst(at + Vector3(0, 0.4, 0), {"amount": 22, "life": 0.7, "speed": 4.4, "spread": 75.0, "mesh": drip, "radius": 0.15, "gravity": Vector3(0, -12, 0)})

## A cloud of tiny ladybirds circles somebody once and flies off.
func swarm(at: Vector3, color: Color, time: float, amount := 9) -> void:
	var shell := flat(color, 0.12, 0.25)
	var dark := flat(Color("121113"), 0.0, 0.3)
	var wing := flat(Color(0.92, 0.95, 1.0, 0.30))
	wing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wing.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in amount:
		var bug := Node3D.new()
		add_child(bug)
		solid(bead(0.10, 0.75), shell, bug)
		solid(bead(0.055), dark, bug).position = Vector3(0.09, -0.01, 0)
		for s in [-1, 1]:
			solid(bead(0.02), dark, bug).position = Vector3(-0.02, 0.062, s * 0.045)
			var flap := solid(bead(0.10), wing, bug)
			flap.scale = Vector3(0.42, 0.06, 1.0)
			flap.rotation = Vector3(s * -0.35, s * 0.35, 0)
			flap.position = Vector3(-0.05, 0.075, s * 0.12)
		var start := i * TAU / amount
		var tall := randf_range(0.35, 1.05)
		var wide := randf_range(0.72, 1.0)
		var fly := func(t: float):
			var a := start + t * TAU * 1.35
			var far := lerpf(3.4, wide, smoothstep(0.0, 0.30, t)) + smoothstep(0.74, 1.0, t) * 3.0
			var height := tall + (1.0 - smoothstep(0.0, 0.3, t)) * 1.6 + smoothstep(0.74, 1.0, t) * 2.2 + sin(t * 30.0 + i) * 0.05
			var next := at + Vector3(cos(a) * far, height, sin(a) * far)
			var way := next - bug.position
			if way.length() > 0.001: bug.rotation.y = atan2(-way.z, way.x)
			bug.position = next
			bug.scale = Vector3.ONE * minf(1.0, minf(t, 1.0 - t) * 12.0 + 0.01)
		fly.call(0.0)
		var tween := create_tween()
		tween.tween_method(fly, 0.0, 1.0, time)
		tween.tween_callback(bug.queue_free)

## A bubble closes around somebody.
func bubble(at: Vector3, color: Color) -> void:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type spatial; render_mode unshaded, blend_add, depth_draw_never, shadows_disabled; uniform vec4 tint : source_color; uniform float fade = 1.0; void fragment() { float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.4); ALBEDO = tint.rgb; ALPHA = (0.05 + rim) * fade; }"
	m.set_shader_parameter("tint", color)
	var ball := solid(bead(0.95, 0.85), m)
	ball.position = at + Vector3(0, 0.35, 0)
	ball.scale = Vector3.ONE * 0.3
	var tween := create_tween()
	tween.tween_property(ball, "scale", Vector3.ONE, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_interval(0.25)
	tween.tween_method(func(v: float): m.set_shader_parameter("fade", v), 1.0, 0.0, 0.4)
	tween.tween_callback(ball.queue_free)

func crumble(at: Vector3) -> void:
	clods(at + Vector3(0, 0.3, 0), 26, 6.5, Color("6b4526"))
	dust(at + Vector3(0, 0.3, 0), 20, 1.5)
	var straw := BoxMesh.new()
	straw.size = Vector3(0.22, 0.014, 0.018)
	straw.material = flat(Color("d8bd78"), 0.0, 0.9)
	burst(at + Vector3(0, 0.45, 0), {"amount": 18, "life": 1.1, "speed": 5.0, "spread": 80.0, "mesh": straw, "radius": 0.25, "turn": true})

func splash(at: Vector3) -> void:
	burst(at, {"amount": 44, "life": 0.8, "speed": 5.2, "spread": 28.0, "size": 0.10, "color": Color(0.75, 0.92, 0.9, 0.85), "radius": 0.3})
	wave(at, Color(0.6, 0.9, 0.85, 0.5), 1.2, 0.8)

func steam(from: Vector3, to: Vector3) -> void:
	var way := to - from
	burst(from, {"amount": 90, "life": 0.55, "explosive": 0.45, "dir": way.normalized(), "spread": 9.0, "speed": way.length() * 2.4, "gravity": Vector3(0, 0.8, 0), "damp": 1.0,
		"size": 0.42, "grow": 2.2, "puff": true, "color": Color(1.0, 0.86, 0.55, 0.75), "end": Color(0.95, 0.9, 0.8, 0), "radius": 0.06})
	burst(from, {"amount": 50, "life": 0.4, "explosive": 0.5, "dir": way.normalized(), "spread": 7.0, "speed": way.length() * 3.0, "gravity": Vector3.ZERO, "size": 0.12, "add": true, "color": Color(1.0, 0.6, 0.2)})
	light(from, Color(1, 0.7, 0.35), 6, 4, 0.4)

## `low`: coals that only smoulder.
func fire(at: Vector3, low := false) -> Node3D:
	var root := Node3D.new()
	root.position = at
	add_child(root)
	var flame := burst(Vector3.ZERO, {"once": false, "explosive": 0.0, "amount": 9 if low else 26, "life": 0.6 if low else 0.75, "speed": 0.6 if low else 1.1, "spread": 14.0, "gravity": Vector3(0, 1.8, 0), "size": 0.42,
		"puff": true, "add": true, "color": Color(1.0, 0.42, 0.10, 0.34 if low else 0.75), "end": Color(0.9, 0.08, 0.0, 0), "radius": 0.48})
	flame.reparent(root, false)
	var embers := burst(Vector3.ZERO, {"once": false, "explosive": 0.0, "amount": 10, "life": 1.4, "speed": 1.6, "spread": 25.0, "gravity": Vector3(0, 0.8, 0), "size": 0.05, "add": true, "color": Color(1.0, 0.7, 0.3), "radius": 0.5})
	embers.reparent(root, false)
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.5, 0.18)
	l.light_energy = 1.1 if low else 1.6
	l.omni_range = 2.6
	l.position.y = 0.5
	root.add_child(l)
	return root

func drop(from: Vector3, to: Vector3, big: bool, duration := 0.45) -> void:
	var orb := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.20 if big else 0.13
	mesh.height = mesh.radius * 2.0
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("ff9a2e")
	m.emission_enabled = true
	m.emission = Color("ff7a18")
	m.emission_energy_multiplier = 2.6
	mesh.material = m
	orb.mesh = mesh
	orb.position = from
	add_child(orb)
	var trail := burst(Vector3.ZERO, {"once": false, "explosive": 0.0, "amount": 40, "life": 0.4, "speed": 0.4, "gravity": Vector3.ZERO, "size": 0.26, "puff": true, "color": Color(1, 0.8, 0.5, 0.6), "end": Color(0.8, 0.7, 0.6, 0), "radius": 0.05})
	trail.reparent(orb, false)
	var tween := create_tween()
	tween.tween_method(func(t: float): orb.position = from.lerp(to, t) + Vector3(0, sin(t * PI) * 2.3, 0), 0.0, 1.0, duration)
	tween.tween_callback(orb.queue_free)

func dart(from: Vector3, to: Vector3, duration: float) -> void:
	var tween := create_tween()
	var orb := burst(from, {"once": false, "explosive": 0.0, "amount": 50, "life": 0.28, "speed": 0.5, "gravity": Vector3.ZERO, "size": 0.24, "puff": true, "add": true, "color": Color(0.65, 1.0, 0.2, 0.9), "end": Color(0.2, 0.6, 0.05, 0), "radius": 0.06})
	tween.tween_property(orb, "position", to, duration)
	tween.tween_callback(func(): orb.emitting = false)
	tween.tween_interval(0.4)
	tween.tween_callback(orb.queue_free)
