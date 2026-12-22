extends Node

const RHINO: PackedScene = preload("res://art/rhinoceros.glb")
const STAG: PackedScene = preload("res://art/stag.glb")
const BOMBARDIER: PackedScene = preload("res://art/bombardier.glb")
const SCOUT: PackedScene = preload("res://art/scout.glb")
const TOON: Shader = preload("res://art/beetle_toon.gdshader")
const VIEWPORT_SIZE := Vector2i(448, 280)
const TEAM_ENAMEL := [Color("#eeac31"), Color("#38afa7")]

class Leg:
	var hip: Vector3
	var knee: Vector3
	var ankle: Vector3
	var toe: Vector3
	var pieces: Array[Node3D] = []
	var rest_bases: Array[Basis] = []

	func _init(root: Node3D) -> void:
		var prefix := String(root.name) + "_"
		hip = root.get_node(prefix + "Hip").position
		knee = root.get_node(prefix + "Knee").position
		ankle = root.get_node(prefix + "Ankle").position
		toe = root.get_node(prefix + "Toe").position
		for label in ["Femur", "Tibia", "Tarsus", "KneeJoint"]:
			var piece := root.get_node(prefix + label) as Node3D
			pieces.append(piece)
			rest_bases.append(piece.basis)

	func pose(phase: float, amount: float, direction: float, dragging: bool) -> void:
		var stride := cos(phase) * amount * (0.25 if dragging else 0.31) * direction
		var lift := maxf(0.0, -sin(phase)) * amount * 0.16
		var raised_ankle := ankle + Vector3(stride, lift, 0)
		var raised_toe := toe + Vector3(stride, lift, 0)
		var moved_knee := knee + Vector3(stride * 0.38, lift * 0.4, 0)
		place(0, hip, moved_knee, knee - hip)
		place(1, moved_knee, raised_ankle, ankle - knee)
		place(2, raised_ankle, raised_toe, toe - ankle)
		pieces[3].position = moved_knee

	func place(index: int, from: Vector3, to: Vector3, rest: Vector3) -> void:
		var axis := to - from
		pieces[index].position = (from + to) * 0.5
		pieces[index].basis = Basis(Quaternion(rest.normalized(), axis.normalized())) 			* rest_bases[index] * Basis.from_scale(Vector3(1, axis.length() / rest.length(), 1))

class Rig:
	var model: Node3D
	var body: Node3D
	var legs: Array[Leg] = []
	var jaws: Array[Node3D] = []
	var inserts: Array[Node3D] = []
	var kit := -1

	func _init(instance: Node3D) -> void:
		model = instance
		body = model.find_child("BeetleBody", true, false) as Node3D
		for side in range(2):
			for index in range(3):
				var root := body.get_node("Leg_%d_%d" % [side, index]) as Node3D
				legs.append(Leg.new(root))
		for label in ["JawNear", "JawFar"]:
			var jaw := body.get_node_or_null(label) as Node3D
			if jaw != null:
				jaws.append(jaw)
				for child in jaw.get_children():
					if String(child.name).begins_with("Clamp"):
						inserts.append(child)

	func set_kit(value: int) -> void:
		kit = value
		if value < 2:
			model.find_child("StripedT", true, false).visible = value == 0
			model.find_child("LowShoe", true, false).visible = value == 1
		if value in [4, 5]:
			body.get_node("WideVent").visible = value == 4
			body.get_node("NarrowVent").visible = value == 5
		for insert in inserts:
			insert.visible = value == 3

	func pose(cycle: float, stride: float, direction: float, dragging: bool, jaw_open: float, tilt: float) -> void:
		for index in range(legs.size()):
			legs[index].pose(cycle + (PI if index % 2 == 1 else 0.0), stride, direction, dragging)
		var bob := absf(sin(cycle)) * stride * 0.036
		model.position.y = bob
		body.rotation.z = tilt - (0.07 if dragging else 0.0)
		if jaws.size() == 2:
			jaws[0].rotation.y = -jaw_open
			jaws[1].rotation.y = jaw_open

var viewports: Array[SubViewport] = []
var rhinos: Array[Rig] = []
var stags: Array[Rig] = []
var bombardiers: Array[Rig] = []
var scouts: Array[Rig] = []
var painted: Array[Dictionary] = [{}, {}]

func _ready() -> void:
	for unit in range(4):
		make_viewport(unit / 2)

func sprite(unit: int) -> Texture2D:
	return viewports[unit].get_texture()

func pose(unit: int, kit: int, cycle: float, stride: float, direction: float, dragging: bool, jaw_open: float, tilt: float) -> void:
	var rig := rhinos[unit] if kit < 2 else (stags[unit] if kit < 4 else bombardiers[unit] if kit < 6 else scouts[unit])
	var changed := rig.kit != kit or not rig.model.visible
	rhinos[unit].model.visible = kit < 2
	stags[unit].model.visible = kit in [2, 3]
	bombardiers[unit].model.visible = kit in [4, 5]
	scouts[unit].model.visible = kit == 6
	if changed:
		rig.set_kit(kit)
	rig.pose(cycle, stride, direction, dragging, jaw_open, tilt)
	viewports[unit].render_target_update_mode = SubViewport.UPDATE_ONCE

func make_viewport(team: int) -> void:
	var viewport := SubViewport.new()
	viewport.size = VIEWPORT_SIZE
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	add_child(viewport)
	viewports.append(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.26
	viewport.add_child(camera)
	camera.position = Vector3(0.23, 3.06, 7.0)
	camera.look_at(Vector3(0.23, 0.88, 0))
	camera.make_current()
	add_light(viewport, Vector3(-47, -26, 0), Color("#fff1da"), 0.86)
	add_light(viewport, Vector3(-29, 145, 0), Color("#b9e3ed"), 0.36)
	rhinos.append(add_rig(viewport, RHINO, team))
	stags.append(add_rig(viewport, STAG, team))
	bombardiers.append(add_rig(viewport, BOMBARDIER, team))
	scouts.append(add_rig(viewport, SCOUT, team))

func add_rig(viewport: SubViewport, packed: PackedScene, team: int) -> Rig:
	var model := packed.instantiate() as Node3D
	model.visible = false
	viewport.add_child(model)
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		for index in range(mesh.get_surface_override_material_count()):
			var original := mesh.get_active_material(index) as StandardMaterial3D
			if original == null:
				continue
			var key := original.resource_name
			if not painted[team].has(key):
				var shader := ShaderMaterial.new()
				shader.shader = TOON
				shader.set_shader_parameter("enamel", TEAM_ENAMEL[team] if key == "TeamPaint" else original.albedo_color)
				shader.set_shader_parameter("material_roughness", original.roughness)
				shader.set_shader_parameter("edge_sheen", 0.045 if key == "Eye" else 0.09)
				painted[team][key] = shader
			mesh.set_surface_override_material(index, painted[team][key])
	return Rig.new(model)

func add_light(parent: Node, rotation_degrees: Vector3, color: Color, strength: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = rotation_degrees
	light.light_color = color
	light.light_energy = strength
	parent.add_child(light)
