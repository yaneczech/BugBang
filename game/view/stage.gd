class_name Stage
extends Node3D
## Light, atmosphere and the camera rig shared by the battle and menu scenes.

var camera := Camera3D.new()
var attributes := CameraAttributesPractical.new()
var environment := Environment.new()
var sun := DirectionalLight3D.new()
var focus := Vector3(0, 0.3, 0.55)
var focus_target := Vector3(0, 0.3, 0.55)
var home_focus := Vector3(0, 0.3, 0.55)
var orbit := 0.0
var orbit_target := 0.0
var pitch := 49.0
var pitch_target := 49.0
var distance := 22.5
var distance_target := 22.5
var trauma := 0.0
var kick := Vector3.ZERO
var time := 0.0
var drift := 0.0
var scenery: StandardMaterial3D
var motes := GPUParticles3D.new()

func _ready() -> void:
	var sky := Sky.new()
	var paint := ProceduralSkyMaterial.new()
	paint.sky_top_color = Color("86a8b8")
	paint.sky_horizon_color = Color("f3d9a0")
	paint.ground_bottom_color = Color("2c3a1a")
	paint.ground_horizon_color = Color("9aa05a")
	paint.sky_energy_multiplier = 1.0
	sky.sky_material = paint
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("3b4a24")
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.5
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 0.92
	environment.ssao_enabled = true
	environment.ssao_radius = 0.7
	environment.ssao_intensity = 2.6
	environment.ssao_power = 1.6
	environment.ssil_enabled = false
	environment.ssil_intensity = 0.4
	environment.glow_enabled = true
	environment.glow_intensity = 0.4
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 1.05
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.fog_enabled = false
	environment.fog_light_color = Color("d9b878")
	environment.fog_density = 0.004
	environment.fog_sun_scatter = 0.2
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.03
	environment.adjustment_saturation = 0.96
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	sun.rotation_degrees = Vector3(-43, -128, 0)
	sun.light_color = Color("ffe2b0")
	sun.light_energy = 2.3
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.light_angular_distance = 0.8
	sun.directional_shadow_max_distance = 42.0
	# Nothing stands closer to the camera than half of this, so four splits would leave
	# half of the shadow map empty and draw everything twice as often.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.45
	sun.shadow_bias = 0.03
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30, 40, 0)
	fill.light_color = Color("8fb6c9")
	fill.light_energy = 0.35
	add_child(fill)
	var backdrop := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(64, 36)
	backdrop.mesh = quad
	var picture := StandardMaterial3D.new()
	picture.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	picture.albedo_texture = BoardTerrain.load_texture("garden")
	picture.albedo_color = Color(0.8, 0.8, 0.8)
	scenery = picture
	picture.disable_fog = true
	backdrop.material_override = picture
	backdrop.position = Vector3(0, 6, -24)
	backdrop.name = "Backdrop"
	add_child(backdrop)
	camera.fov = 27.0
	camera.near = 0.5
	camera.far = 120.0
	attributes.dof_blur_far_enabled = true
	attributes.dof_blur_near_enabled = true
	attributes.dof_blur_amount = 0.07
	camera.attributes = attributes
	add_child(camera)
	camera.make_current()
	add_motes()
	add_to_group("graphics")
	refine()
	place()

## The player's choices about the picture; called again whenever they change.
func refine() -> void:
	sun.shadow_enabled = Graphics.now.shadows > 0
	environment.ssao_enabled = Graphics.now.corners == 1
	attributes.dof_blur_far_enabled = Graphics.now.blur == 1
	attributes.dof_blur_near_enabled = Graphics.now.blur == 1

func add_motes() -> void:
	motes.amount = 90
	motes.lifetime = 9.0
	motes.preprocess = 9.0
	motes.visibility_aabb = AABB(Vector3(-14, -2, -12), Vector3(28, 12, 24))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(11, 2.5, 8)
	process.gravity = Vector3(0.05, 0.03, 0)
	process.initial_velocity_min = 0.05
	process.initial_velocity_max = 0.22
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 0.3
	process.scale_min = 0.4
	process.scale_max = 1.3
	var fade := CurveTexture.new()
	fade.curve = Curve.new()
	for point in [Vector2(0, 0), Vector2(0.2, 1), Vector2(0.8, 1), Vector2(1, 0)]:
		fade.curve.add_point(point)
	process.alpha_curve = fade
	motes.process_material = process
	motes.draw_pass_1 = Fx.dot_mesh(0.05, Color(1.0, 0.85, 0.5, 0.55), true)
	motes.position.y = 2.6
	add_child(motes)

## Light, backdrop and what floats in the air of a biome.
func mood(biome: String) -> void:
	var look: Dictionary = BoardTerrain.LOOKS[biome]
	sun.light_color = look.sun
	sun.light_energy = look.power
	scenery.albedo_color = look.sky
	motes.draw_pass_1 = Fx.dot_mesh(0.05, look.motes, true)
	var air := motes.process_material as ParticleProcessMaterial
	if biome == "frost": air.gravity = Vector3(0.05, -0.16, 0)
	if biome == "embers": air.gravity = Vector3(0.06, 0.16, 0)

func shake(amount: float, direction := Vector3.ZERO) -> void:
	amount *= Graphics.now.shaking * 0.5
	trauma = minf(1.0, trauma + amount)
	kick += direction * amount * 0.5

func look_from(at: Vector3, new_distance: float, new_pitch: float, new_orbit: float, instant := false) -> void:
	focus_target = at
	distance_target = new_distance
	pitch_target = new_pitch
	orbit_target = new_orbit
	if instant:
		focus = at; distance = new_distance; pitch = new_pitch; orbit = new_orbit
		place()

func _process(delta: float) -> void:
	time += delta
	var ease_in := 1.0 - exp(-delta * 5.0)
	focus = focus.lerp(focus_target, ease_in)
	orbit = lerpf(orbit, orbit_target, ease_in)
	pitch = lerpf(pitch, pitch_target, ease_in)
	distance = lerpf(distance, distance_target, ease_in)
	trauma = move_toward(trauma, 0.0, delta * 1.9)
	kick = kick.lerp(Vector3.ZERO, 1.0 - exp(-delta * 10.0))
	place()

func place() -> void:
	var yaw := deg_to_rad(orbit + sin(time * 0.17) * drift)
	var tilt := deg_to_rad(pitch)
	var back := Vector3(sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt))
	camera.position = focus + back * distance + kick
	camera.look_at(focus + kick * 0.5)
	var s := trauma * trauma
	camera.rotate_object_local(Vector3.RIGHT, sin(time * 47.0) * s * 0.018)
	camera.rotate_object_local(Vector3.UP, cos(time * 41.0) * s * 0.018)
	camera.rotate_object_local(Vector3.BACK, sin(time * 37.0) * s * 0.022)
	var spread := clampf(distance / 22.5, 0.15, 1.2)
	attributes.dof_blur_far_distance = distance + 5.4 * spread
	attributes.dof_blur_far_transition = 7.0 * spread
	attributes.dof_blur_near_distance = distance - 4.6 * spread
	attributes.dof_blur_near_transition = 4.0 * spread
	var backdrop := get_node_or_null("Backdrop") as Node3D
	if backdrop != null:
		var flat := Vector3(-sin(yaw), 0, -cos(yaw))
		backdrop.position = flat * 25.0 + Vector3(0, 2.0, 0)
		backdrop.rotation = Vector3(-tilt * 0.55, yaw, 0)
