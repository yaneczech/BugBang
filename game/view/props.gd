class_name Props
extends Node3D
## Static pieces on the board (cocoon, puffball, cap, nail, rock) and shared materials.

static var cache := {}
var kind := ""
var unit_id := -1
var meshes: Array[MeshInstance3D] = []
var time := randf() * 8.0
var shake := 0.0
var rolled := Basis()
var roll_by := 0.0

## `piece`: something that stands on the board, so the ground lines stay behind it.
static func surface(label: String, piece := false) -> Material:
	if piece:
		if not cache.has(label + "!"):
			var twin := surface(label).duplicate() as ShaderMaterial
			twin.shader = Shader.new()
			twin.shader.code = (surface(label) as ShaderMaterial).shader.code.replace("render_mode cull_disabled;", "render_mode cull_disabled;\nstencil_mode write, compare_always, 1;")
			cache[label + "!"] = twin
		return cache[label + "!"]
	if cache.has(label):
		return cache[label]
	var m := ShaderMaterial.new()
	if label in ["Leaf", "Petal"]:
		m.shader = preload("res://game/shaders/foliage.gdshader")
		if label == "Petal":
			m.set_shader_parameter("root", Color("e9d9c4"))
			m.set_shader_parameter("tip", Color("fffaf0"))
			m.set_shader_parameter("sway", 0.02)
		cache[label] = m
		return m
	m.shader = preload("res://game/shaders/prop.gdshader")
	var set_look := func(tint: String, tint_b: String, rough: float, metal := 0.0, grain := 0.5):
		m.set_shader_parameter("tint", Color(tint))
		m.set_shader_parameter("tint_b", Color(tint_b))
		m.set_shader_parameter("roughness", rough)
		m.set_shader_parameter("metal", metal)
		m.set_shader_parameter("grain_scale", grain)
	match label:
		"Dung": set_look.call("8a6238", "3a2413", 0.95, 0.0, 0.8)
		"Silk":
			set_look.call("c08444", "6e431c", 0.5, 0.0, 1.1)
			m.set_shader_parameter("inner_glow", 0.28)
		"Flesh": set_look.call("b0986c", "6b5338", 0.75, 0.0, 0.5)
		"Gill": set_look.call("9a7650", "5f4128", 0.85)
		"Rust": set_look.call("9c4a1e", "3c1d10", 0.7, 0.35, 0.7)
		"Metal": set_look.call("8e8a82", "5a3a24", 0.45, 0.7)
		"Stone": set_look.call("7f776c", "3d3832", 0.85, 0.0, 0.45)
		"Bark": set_look.call("7a5a3c", "33231a", 0.9, 0.0, 0.6)
		"Paint": set_look.call("f4b51e", "b4720c", 0.8)
		"CapTop":
			set_look.call("ffffff", "ffffff", 0.32, 0.45)
			m.set_shader_parameter("use_cover", true)
			m.set_shader_parameter("cover", BoardTerrain.load_texture("cap"))
		"DryLeaf":
			set_look.call("ffffff", "ffffff", 0.7)
			m.set_shader_parameter("use_cover", true)
			m.set_shader_parameter("cutout", true)
			m.set_shader_parameter("cover", BoardTerrain.load_texture("leaf"))
		_: set_look.call("a08060", "503828", 0.8)
	cache[label] = m
	return m

func setup(new_kind: String) -> void:
	kind = new_kind
	var scene: Node3D = load("res://game/assets/models/%s.glb" % kind).instantiate()
	add_child(scene)
	scene.scale = Vector3.ONE * {"cocoon": 0.92, "puffball": 0.86, "cap": 0.92, "ball": 0.95, "nail": 0.95, "rock": 1.0}[kind]
	scene.rotation.y = randf() * TAU
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for index in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(index, surface(mesh.mesh.surface_get_material(index).resource_name, true))
		meshes.append(mesh)
	if kind == "cocoon":
		var glow := OmniLight3D.new()
		glow.light_color = Color("ffb25a")
		glow.light_energy = 0.7
		glow.omni_range = 1.7
		glow.position.y = 0.8
		add_child(glow)

func _process(delta: float) -> void:
	time += delta
	shake = move_toward(shake, 0.0, delta * 2.6)
	var body := get_child(0) as Node3D
	body.rotation.x = sin(time * 34.0) * shake * 0.12
	body.rotation.z = cos(time * 29.0) * shake * 0.12
	if kind == "ball":      # turns around its middle, not around its foot
		body.transform = Transform3D(rolled.scaled(Vector3.ONE * 0.95), Vector3(0, 0.5, 0) - rolled * Vector3(0, 0.5, 0))
	if kind == "puffball":
		body.scale = Vector3.ONE * 0.86 * (1.0 + sin(time * 2.0) * 0.012 + shake * 0.10)

func flash(color := Color(1, 0.9, 0.7), strength := 1.0) -> void:
	shake = 1.0
	for mesh in meshes:
		mesh.set_instance_shader_parameter("flash_color", color)
	var tween := create_tween()
	tween.tween_method(func(v):
		for mesh in meshes: mesh.set_instance_shader_parameter("flash", v), strength, 0.0, 0.28)

func slide(points: Array) -> Tween:
	var tween := create_tween()
	if kind == "ball":
		var body := get_child(0) as Node3D
		body.position.y = 0.0
		for index in range(1, points.size()):
			var way: Vector3 = (points[index] - points[index - 1]) * Vector3(1, 0, 1)
			var axis := Vector3.UP.cross(way.normalized())
			var start := roll_by
			roll_by += way.length() / 0.5
			tween.tween_property(self, "position", points[index], 0.1)
			tween.parallel().tween_method(func(a: float): rolled = Basis(axis, a), start, roll_by, 0.1)
		return tween
	for index in range(1, points.size()):
		tween.tween_property(self, "position", points[index], 0.075)
		tween.parallel().tween_property(self, "rotation:y", rotation.y + index * 1.3, 0.075)
	return tween

func toss(to: Vector3, height := 1.6, duration := 0.5, _spin := 1.0) -> Tween:
	var from := position
	var tween := create_tween()
	tween.tween_method(func(t: float): position = from.lerp(to, t) + Vector3(0, sin(t * PI) * height, 0), 0.0, 1.0, duration)
	return tween

func die(how: String) -> Tween:
	var tween := create_tween()
	if how == "water":
		tween.tween_property(self, "position:y", position.y - 0.9, 0.6)
	else:
		tween.tween_property(self, "scale", Vector3(1.35, 0.1, 1.35), 0.12)
	tween.tween_callback(queue_free)
	return tween
