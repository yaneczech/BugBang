class_name BugActor
extends Node3D
## Procedurally animated creature: planted feet, two-bone IK, spring body.

const SCALE := 0.62
const PAINT := {
	"rhino": {"base": "f2a01c", "second": "15130f", "stripe": "eadfc2", "stripe2": "14120f", "pattern": 1, "scale": 3.4, "horn": 2, "horn_scale": 6.0, "gloss": 0.85, "size": 1.0},
	"stag": {"base": "9c1b16", "second": "3a0808", "stripe": "8d1712", "stripe2": "5a0c0a", "pattern": 0, "scale": 3.0, "horn": 0, "horn_scale": 3.0, "gloss": 0.95, "size": 1.0},
	"bombardier": {"base": "e0702a", "second": "14363a", "stripe": "1c7f83", "stripe2": "f0e2bd", "pattern": 4, "scale": 1.15, "horn": 0, "horn_scale": 3.0, "gloss": 0.8, "size": 0.96},
	"scout": {"base": "2fa05a", "second": "0f3f34", "stripe": "2c9c57", "stripe2": "f3e8c6", "pattern": 3, "scale": 4.2, "horn": 0, "horn_scale": 3.0, "gloss": 0.95, "size": 0.94, "irid": 0.45, "metal": 0.4},
	"dung": {"base": "0e5a3c", "second": "15130f", "stripe": "0e5a3c", "stripe2": "14120f", "pattern": 0, "scale": 3.0, "horn": 0, "horn_scale": 3.0, "gloss": 0.95, "size": 0.98},
	"diver": {"base": "46521a", "second": "15130f", "stripe": "46521a", "stripe2": "14120f", "pattern": 0, "scale": 3.0, "horn": 0, "horn_scale": 3.0, "gloss": 0.95, "size": 0.98},
	"ladybird": {"base": "d8180f", "second": "15130f", "stripe": "d8180f", "stripe2": "14120f", "pattern": 0, "scale": 3.0, "horn": 0, "horn_scale": 3.0, "gloss": 0.95, "size": 0.98},
	"click": {"base": "e4521a", "second": "15130f", "stripe": "e4521a", "stripe2": "14120f", "pattern": 0, "scale": 3.0, "horn": 0, "horn_scale": 3.0, "gloss": 0.95, "size": 0.98},
	"ant": {"base": "5a2412", "second": "1c0c07", "stripe": "2a120b", "stripe2": "a2491c", "pattern": 4, "scale": 3.6, "gloss": 1.0, "size": 0.86, "wear": 0.08},
	"soldier": {"base": "b5240f", "second": "1a0a07", "stripe": "1d0c09", "stripe2": "c4300f", "pattern": 4, "scale": 4.0, "gloss": 1.0, "size": 1.04, "wear": 0.08},
	"stinkbug": {"base": "4f8f22", "second": "2c4413", "stripe": "7fb52e", "stripe2": "23420f", "pattern": 3, "scale": 6.0, "gloss": 1.0, "size": 1.0, "wear": 0.05},
	"wasp": {"base": "f4bd12", "second": "15110a", "stripe": "f2b60e", "stripe2": "100d08", "pattern": 4, "scale": 4.6, "gloss": 1.0, "size": 0.92, "wear": 0.04},
	"tick": {"base": "7a2412", "second": "1a0a06", "stripe": "a9906a", "stripe2": "5b2f1c", "pattern": 4, "scale": 3.4, "gloss": 1.0, "size": 0.86, "wear": 0.06},
	"pillbug": {"base": "3f556f", "second": "1e2833", "stripe": "4b6480", "stripe2": "d6c594", "pattern": 3, "scale": 7.0, "gloss": 1.0, "size": 1.12, "wear": 0.08},
	"mantis": {"base": "6fae2c", "second": "e07a9a", "stripe": "86c03a", "stripe2": "4f8a1c", "pattern": 1, "scale": 3.0, "gloss": 1.0, "size": 1.22, "wear": 0.04},
}
## Racing liveries of the four beetles: warm for the first player, cool for the second.
const LIVERY := {
	"rhino": [{"base": "15202e", "limb": "141b26", "horn": "1b2635"}, {"base": "1768a0", "limb": "14598c", "horn": "1a6ea8"}],
	"stag": [{"base": "f2a010", "limb": "e8960c", "horn": "f0a012"}, {"base": "2f55b8", "limb": "2747a0", "horn": "2f55b8"}],
	"bombardier": [{"base": "f3efe4", "limb": "17161a", "horn": "17161a"}, {"base": "eef2f4", "limb": "141a2a", "horn": "141a2a"}],
	"scout": [{"base": "d01d12", "limb": "17120f", "horn": "1a1412"}, {"base": "0c8f9c", "limb": "10181c", "horn": "10181c"}],
	"dung": [{"base": "0b5a3a", "limb": "0c2f22", "horn": "e9dcb8"}, {"base": "5343b4", "limb": "2a2166", "horn": "dfe4f2"}],
	"diver": [{"base": "39470f", "limb": "c98a12", "horn": "c98a12"}, {"base": "0d2f66", "limb": "2a9fc4", "horn": "2a9fc4"}],
	"ladybird": [{"base": "d3170e", "limb": "141214", "horn": "141214"}, {"base": "2f86dc", "limb": "10182c", "horn": "10182c"}],
	"click": [{"base": "e44a12", "limb": "17120f", "horn": "e44a12"}, {"base": "c9d6e2", "limb": "142a52", "horn": "c9d6e2"}],
}
const SHADER := preload("res://game/shaders/bug.gdshader")
const WING := preload("res://game/shaders/wing.gdshader")

static var wear_map: Texture2D
static var material_cache := {}

class Leg:
	var hip := Vector3.ZERO
	var rest := Vector3.ZERO
	var planted := Vector3.ZERO
	var from := Vector3.ZERO
	var time := 1.0
	var pair := 0
	var femur: MeshInstance3D
	var tibia: MeshInstance3D
	var tarsus: MeshInstance3D

## A part that flies on its own: one shell, or a whole snapped-off leg.
class Piece:
	var meshes: Array[MeshInstance3D] = []
	var offsets: Array[Transform3D] = []
	var frame := Transform3D()        # around the middle of the part
	var half := Vector3.ONE * 0.05
	var velocity := Vector3.ZERO
	var spin := Vector3.ZERO
	var bounces := 0

var kind := ""
var side := 0                     # 1 wears the livery of the second player
var unit_id := -1
var ground: Callable = func(_x, _z): return 0.0
var rig: Node3D
var body: Node3D
var parts := {}
var rest_pose := {}
var legs: Array[Leg] = []
var lengths := Vector3.ONE
var size := 1.0
var meshes: Array[GeometryInstance3D] = []
var airborne := false
var flying := false
var dead := false
var pieces: Array[Piece] = []     # after an explosion there is no beetle, only these
var scattered := 0.0
var rolling := false
var hover := 0.0
var winged := false               # walks on land, takes off to cross anything else
var water: Callable = func(_x, _z): return false
var time := randf() * 10.0
var yaw := 0.0
var yaw_target := 0.0
var lean := Vector3.ZERO          # x roll, y lift, z pitch
var lean_target := Vector3.ZERO
var lunge := 0.0                  # along facing
var jaw := 0.0
var elytra_open := 0.0
var elytra_target := 0.0
var arm_strike := 0.0
var head_look := 0.0
var tremble := 0.0
var last_position := Vector3.ZERO
var speed := 0.0
var brace_amount := 0.0
var bracing := false

func setup(new_kind: String, new_side := 0) -> void:
	kind = new_kind
	side = new_side
	var look: Dictionary = PAINT[kind]
	size = SCALE * look.size
	rig = load("res://game/assets/models/%s.glb" % kind).instantiate()
	rig.scale = Vector3.ONE * size
	add_child(rig)
	body = rig.find_child("Body", true, false)
	flying = kind == "wasp"
	hover = 0.62 if flying else 0.0
	winged = kind == "ladybird"
	for node in rig.find_children("*", "Node3D", true, false):
		if node is MeshInstance3D:
			parts[String(node.name)] = node
			rest_pose[String(node.name)] = node.transform
	for label in parts:
		var mesh: MeshInstance3D = parts[label]
		paint(mesh, look)
		var pivot: Vector3 = to_rig(mesh)
		mesh.set_instance_shader_parameter("pivot", pivot)
		meshes.append(mesh)
	for index in 20:
		var hip := rig.find_child("Hip_%d" % index, true, false) as Node3D
		if hip == null:
			break
		var foot := rig.find_child("Foot_%d" % index, true, false) as Node3D
		var leg := Leg.new()
		leg.hip = hip.position
		leg.rest = foot.position
		leg.pair = (index / 2 + index % 2) % 2
		leg.femur = clone_part("Femur")
		leg.tibia = clone_part("Tibia")
		leg.tarsus = clone_part("Tarsus")
		legs.append(leg)
	# The marker is stored as (femur, tibia, tarsus) in Blender axes.
	var measure: Vector3 = (rig.find_child("Lengths", true, false) as Node3D).position
	lengths = Vector3(measure.x, -measure.z, measure.y)
	for label in ["Femur", "Tibia", "Tarsus"]:
		parts[label].visible = false
	if parts.has("Ball"):
		parts["Ball"].visible = false
	if kind not in ["wasp"]:
		for label in ["WingL", "WingR"]:
			if parts.has(label): parts[label].visible = false
	last_position = position

func to_rig(node: Node3D) -> Vector3:
	var at := Vector3.ZERO
	var step := node
	while step != null and step != rig:
		at = step.transform * at
		step = step.get_parent() as Node3D
	return at

func clone_part(label: String) -> MeshInstance3D:
	var source: MeshInstance3D = parts[label]
	var copy := MeshInstance3D.new()
	copy.mesh = source.mesh
	for index in source.mesh.get_surface_count():
		copy.set_surface_override_material(index, source.get_surface_override_material(index))
	copy.top_level = true
	copy.set_instance_shader_parameter("pivot", Vector3(0, 0.45, 0))
	add_child(copy)
	meshes.append(copy)
	return copy

func paint(mesh: MeshInstance3D, look: Dictionary) -> void:
	for index in mesh.mesh.get_surface_count():
		var original := mesh.mesh.surface_get_material(index)
		mesh.set_surface_override_material(index, surface(original.resource_name, look))

func surface(label: String, look: Dictionary) -> Material:
	var key := "%s%d%s" % [kind, side, label]
	if material_cache.has(key):
		return material_cache[key]
	var material := ShaderMaterial.new()
	if label == "Wing":
		material.shader = WING
		material_cache[key] = material
		return material
	material.shader = SHADER
	if wear_map == null:
		wear_map = load("res://game/assets/textures/enamel.png")
	material.set_shader_parameter("wear_map", wear_map)
	material.set_shader_parameter("grain_map", preload("res://game/assets/textures/soil.jpg"))
	material.set_shader_parameter("relief_map", preload("res://game/assets/textures/soil_n.png"))
	var base := Color(look.base)
	var second := Color(look.second)
	var pattern := 0
	var scale_value := 3.0
	var gloss: float = look.gloss
	var wear: float = look.get("wear", 0.68)
	match label:
		"Pattern":
			base = Color(look.stripe)
			second = Color(look.stripe2)
			pattern = look.pattern
			scale_value = look.scale
		"Horn":
			pattern = look.get("horn", 0)
			scale_value = look.get("horn_scale", 3.0)
			if kind == "stag": base = Color("5e100c")
			if kind == "scout": base = Color("b9793b")
			if kind == "mantis": base = Color("e58aa4")
		"Dark":
			base = Color("191512"); wear = 0.1
		"Chitin":
			base = Color("4b2a17") if look.get("wear", 0.5) > 0.4 else Color(look.second).lightened(0.08)
			wear = 0.05; gloss *= 0.9
		"Joint":
			base = Color("8a4f24") if look.get("wear", 0.5) > 0.4 else Color(look.base).darkened(0.25)
			wear = 0.05; gloss *= 0.9
		"Belly":
			base = Color("3a2114"); wear = 0.1; gloss *= 0.4
			if kind == "mantis": base = Color("a7b75a")
		"Eye":
			base = Color("0b0909"); wear = 0.0; gloss = 1.0
			if kind == "mantis": base = Color("c9a53a")
			if kind == "scout": base = Color("3a1d12")
	# Wild insects share the lacquer of the racers, only without numbers and sponsors.
	material.set_shader_parameter("lacquer", 1.0)
	if LIVERY.has(kind):
		var coat: Dictionary = LIVERY[kind][side]
		pattern = 0
		wear = 0.16
		gloss = 1.0
		match label:
			"Paint": base = Color(coat.base)
			"Shell", "Shield":
				base = Color(coat.base)
				material.set_shader_parameter("use_livery", true)
				material.set_shader_parameter("livery", load("res://game/assets/textures/livery_%s_%d.png" % [kind, side]))
			"Limb":
				base = Color(coat.limb)
				material.set_shader_parameter("tip_axis", Vector3(1, 0, 0))
				material.set_shader_parameter("tip_range", Vector2(0.36, 0.60) if kind == "stag" else Vector2(9, 10))
			"Horn":
				base = Color(coat.horn)
				material.set_shader_parameter("tip_axis", Vector3(0, 1, 0) if kind == "rhino" else Vector3(1, 0, 0))
				material.set_shader_parameter("tip_range", {"rhino": Vector2(1.25, 1.75), "stag": Vector2(1.45, 1.85)}.get(kind, Vector2(1.0, 1.3)))
			"Dark": base = Color("0f0f11"); wear = 0.0
			"Joint": base = Color(coat.limb) if kind == "stag" else Color("2a1a12"); wear = 0.0; gloss = 0.7
			"Belly": base = Color("120f0e"); wear = 0.0; gloss = 0.6
			"Eye": base = Color("060607"); wear = 0.0
	material.set_shader_parameter("base_color", base)
	material.set_shader_parameter("second_color", second)
	material.set_shader_parameter("pattern", pattern)
	material.set_shader_parameter("pattern_scale", scale_value)
	material.set_shader_parameter("wear", wear)
	material.set_shader_parameter("gloss", gloss)
	material.set_shader_parameter("iridescence", (0.0 if LIVERY.has(kind) else look.get("irid", 0.0)) if label in ["Paint", "Pattern"] else (0.5 if label == "Eye" else 0.0))
	material.set_shader_parameter("metallic_paint", (0.25 if LIVERY.has(kind) and kind != "bombardier" else look.get("metal", 0.0)) if label in ["Paint", "Pattern"] else 0.0)
	material_cache[key] = material
	return material

func shader_value(label: String, value: Variant) -> void:
	for mesh in meshes:
		mesh.set_instance_shader_parameter(label, value)

func plant_all() -> void:
	last_position = position
	for leg in legs:
		leg.planted = foothold(leg, Vector3.ZERO)
		leg.time = 1.0

func foothold(leg: Leg, ahead: Vector3) -> Vector3:
	var at := position + Basis(Vector3.UP, yaw) * (leg.rest * size) + ahead
	at.y = ground.call(at.x, at.z)
	return at

func face(dir: int, instant := false) -> void:
	yaw_target = Hex.angle(dir)
	if instant:
		yaw = yaw_target

func face_point(at: Vector3) -> void:
	yaw_target = atan2(-(at.z - position.z), at.x - position.x)

func _process(delta: float) -> void:
	if rig == null or not is_visible_in_tree():
		return
	delta = minf(delta, 0.05)
	if not pieces.is_empty():
		scatter(delta)
		return
	time += delta
	var travel := position - last_position
	last_position = position
	speed = lerpf(speed, Vector2(travel.x, travel.z).length() / maxf(delta, 0.0001), 1.0 - exp(-delta * 18.0))
	var turn := wrapf(yaw_target - yaw, -PI, PI)
	yaw += turn * (1.0 - exp(-delta * 13.0))
	brace_amount = move_toward(brace_amount, 1.0 if bracing else 0.0, delta * 5.0)
	lean = lean.lerp(lean_target, 1.0 - exp(-delta * 16.0))
	if winged:
		flying = (speed > 0.6 and not airborne) or water.call(position.x, position.z)
		hover = move_toward(hover, 0.5 if flying else 0.0, delta * 3.0)
	elytra_open = move_toward(elytra_open, 1.0 if winged and hover > 0.05 else elytra_target, delta * 6.0)
	var breathe := sin(time * 2.3) * 0.012
	var gait := sin(time * 26.0) * minf(speed * 0.008, 0.028)
	rig.rotation = Vector3(0, yaw, 0)
	rig.position = Basis(Vector3.UP, yaw) * Vector3(lunge, 0, 0)
	rig.position.y = hover + (sin(time * 3.1) * 0.05 if flying else 0.0) + breathe + gait + lean.y - brace_amount * 0.07
	if tremble > 0.0:
		rig.position += Vector3(sin(time * 71.0), 0, cos(time * 83.0)) * 0.018 * tremble
	var tip := Basis.from_euler(Vector3(lean.x, 0, lean.z + (sin(time * 13.0) * 0.02 * minf(speed, 1.0))))
	if not rolling:
		body.transform = Transform3D(tip * rest_pose["Body"].basis, rest_pose["Body"].origin)
	pose_details(turn, delta)
	pose_legs(delta, travel)

func pose_details(turn: float, delta: float) -> void:
	var flutter := sin(time * 95.0)
	for label in ["AntennaL", "AntennaR"]:
		if parts.has(label):
			var s := 1.0 if label.ends_with("L") else -1.0
			var wiggle := Vector3(sin(time * 2.1 + s) * 0.10, sin(time * 1.7 + s * 2.0) * 0.13 * s, sin(time * 3.3 + s * 1.3) * 0.12)
			parts[label].transform = rest_pose[label] * Transform3D(Basis.from_euler(wiggle), Vector3.ZERO)
	for label in ["JawL", "JawR"]:
		if parts.has(label):
			var s := -1.0 if label.ends_with("L") else 1.0
			parts[label].transform = rest_pose[label] * Transform3D(Basis(Vector3.UP, s * (0.10 + jaw * 0.5 + sin(time * 1.9) * 0.025) * -1.0), Vector3.ZERO)
	for label in ["ElytronL", "ElytronR"]:
		if parts.has(label):
			var s := 1.0 if label.ends_with("L") else -1.0
			parts[label].transform = rest_pose[label] * Transform3D(Basis.from_euler(Vector3(s * -0.35, s * -0.95, -0.55) * elytra_open), Vector3.ZERO)
	for label in ["WingL", "WingR"]:
		if parts.has(label):
			var s := 1.0 if label.ends_with("L") else -1.0
			if kind != "wasp":
				parts[label].visible = elytra_open > 0.15
			var beat := flutter * (0.62 if kind == "wasp" else 0.5 * elytra_open)
			parts[label].transform = rest_pose[label] * Transform3D(Basis.from_euler(Vector3(s * (beat - 0.12), s * -0.7 * elytra_open, 0)), Vector3.ZERO)
	if parts.has("Head"):
		head_look = lerpf(head_look, clampf(turn, -0.5, 0.5), 1.0 - exp(-delta * 9.0))
		parts["Head"].transform = rest_pose["Head"] * Transform3D(Basis.from_euler(Vector3(0, head_look + sin(time * 0.9) * 0.05, sin(time * 1.3) * 0.03)), Vector3.ZERO)
	if parts.has("Tail"):
		parts["Tail"].transform = rest_pose["Tail"] * Transform3D(Basis.from_euler(Vector3(0, sin(time * 1.4) * 0.06, sin(time * 2.0) * 0.05 + arm_strike * 0.9)), Vector3.ZERO)
	for label in ["ArmL", "ArmR"]:
		if parts.has(label):
			parts[label].transform = rest_pose[label] * Transform3D(Basis.from_euler(Vector3(0, 0, sin(time * 1.6) * 0.06 - arm_strike * 0.9)), Vector3.ZERO)
	for label in ["ScytheL", "ScytheR"]:
		if parts.has(label):
			parts[label].transform = rest_pose[label] * Transform3D(Basis.from_euler(Vector3(0, 0, 0.12 + arm_strike * 1.9)), Vector3.ZERO)

func pose_legs(delta: float, travel: Vector3) -> void:
	var frame: Transform3D = body.global_transform * rest_pose["Body"].affine_inverse()
	var loose := airborne or flying or dead or rolling
	var velocity := travel / maxf(delta, 0.0001)
	velocity.y = 0
	var stepping := [false, false]
	for leg in legs:
		if leg.time < 1.0:
			stepping[leg.pair] = true
	for index in legs.size():
		var leg := legs[index]
		var hip: Vector3 = frame * leg.hip
		var foot: Vector3
		if loose:
			var curl := 0.55 if dead else 0.75
			var kick := Vector3(sin(time * 17.0 + index * 1.9), sin(time * 21.0 + index), 0) * (0.0 if dead else (0.05 if flying else 0.22))
			var tucked := Vector3(leg.rest.x * curl, -0.12 if not dead else 0.1, leg.rest.z * curl) + kick
			foot = frame * tucked
			leg.planted = foot
			leg.time = 1.0
		else:
			var goal := foothold(leg, velocity * 0.055)
			var gap := leg.planted.distance_to(goal)
			if leg.time >= 1.0 and gap > 0.24 * size and (not stepping[1 - leg.pair] or gap > 0.62 * size):
				leg.time = 0.0
				leg.from = leg.planted
				stepping[leg.pair] = true
			if leg.time < 1.0:
				leg.time = minf(1.0, leg.time + delta * maxf(9.0, speed * 7.0))
				var t := smoothstep(0.0, 1.0, leg.time)
				leg.planted = leg.from.lerp(goal, t) + Vector3(0, sin(leg.time * PI) * 0.17 * size, 0)
			foot = leg.planted
		solve(leg, hip, foot)
		leg.femur.visible = not rolling
		leg.tibia.visible = not rolling
		leg.tarsus.visible = not rolling

func solve(leg: Leg, hip: Vector3, foot: Vector3) -> void:
	var a := lengths.x * size
	var b := lengths.y * size
	var out := foot - hip
	out.y = 0
	out = out.normalized() if out.length() > 0.001 else Vector3.RIGHT
	var ankle := foot + Vector3(0, 0.05 * size, 0) - out * lengths.z * size * 0.55
	var to := ankle - hip
	var d := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.004)
	var axis := to.normalized()
	ankle = hip + axis * d
	var pole := (Vector3.UP * 1.25 + out * 0.35)
	pole = (pole - axis * pole.dot(axis)).normalized()
	var cosine := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var knee := hip + axis * a * cosine + pole * a * sqrt(1.0 - cosine * cosine)
	place(leg.femur, hip, knee)
	place(leg.tibia, knee, ankle)
	place(leg.tarsus, ankle, foot + out * 0.05)

func place(piece: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var x := (to - from).normalized()
	var z := x.cross(Vector3.UP)
	z = z.normalized() if z.length() > 0.01 else Vector3.BACK
	piece.global_transform = Transform3D(Basis(x, z.cross(x), z) * size * (scale.x), from)

# --- acting ------------------------------------------------------------------

func flash(color := Color(1, 0.9, 0.7), strength := 1.0) -> void:
	shader_value("flash_color", color)
	var tween := create_tween()
	tween.tween_method(func(v): shader_value("flash", v), strength, 0.0, 0.28)

func ground_point(cell: Vector2i) -> Vector3:
	var at := Hex.to_world(cell)
	return Vector3(at.x, ground.call(at.x, at.y), at.y)

func walk(points: Array, pace := 0.17) -> Tween:
	var tween := create_tween()
	for index in range(1, points.size()):
		var from: Vector3 = points[index - 1]
		var to: Vector3 = points[index]
		tween.tween_callback(func(): yaw_target = atan2(-(to.z - from.z), to.x - from.x))
		tween.tween_method(func(t: float):
			var at := from.lerp(to, t)
			at.y = maxf(ground.call(at.x, at.z), lerpf(from.y, to.y, t) - 0.12)
			position = at, 0.0, 1.0, pace)
	return tween

func slide(points: Array) -> Tween:
	var tween := create_tween()
	airborne = true
	lean_target = Vector3(0.25, 0.10, 0.35)
	for index in range(1, points.size()):
		var from: Vector3 = points[index - 1]
		var to: Vector3 = points[index]
		tween.tween_method(func(t: float):
			position = from.lerp(to, t) + Vector3(0, sin(t * PI) * 0.12, 0), 0.0, 1.0, 0.11)
	tween.tween_callback(land)
	return tween

func toss(to: Vector3, height := 1.6, duration := 0.5, spin := 1.0) -> Tween:
	var from := position
	airborne = true
	var tween := create_tween()
	tween.tween_method(func(t: float):
		position = from.lerp(to, t) + Vector3(0, sin(t * PI) * height, 0)
		lean = Vector3(0, 0, t * TAU * spin)
		lean_target = lean, 0.0, 1.0, duration)
	tween.tween_callback(func(): lean = Vector3.ZERO; land())
	return tween

func land() -> void:
	airborne = false
	lean_target = Vector3.ZERO
	lean.y = -0.10
	for leg in legs:
		leg.time = 0.0
		leg.from = leg.planted

func strike(style: String) -> Tween:
	var tween := create_tween()
	match style:
		"flip":
			tween.tween_property(self, "lunge", 0.34, 0.13).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			tween.parallel().tween_property(self, "lean_target", Vector3(0, -0.05, -0.38), 0.10)
			tween.tween_property(self, "lean_target", Vector3(0, 0.10, 0.75), 0.05)
			tween.tween_property(self, "lunge", 0.0, 0.3)
			tween.tween_property(self, "lean_target", Vector3.ZERO, 0.02)
		"spray":
			tween.tween_property(self, "yaw_target", yaw_target + PI, 0.02)
			tween.tween_interval(0.20)
			tween.tween_property(self, "lean_target", Vector3(0, 0.04, -0.42), 0.02)
			tween.tween_property(self, "lunge", 0.24, 0.07)
			tween.tween_interval(0.24)
			tween.tween_property(self, "lunge", 0.0, 0.18)
			tween.tween_property(self, "lean_target", Vector3.ZERO, 0.02)
			tween.tween_property(self, "yaw_target", yaw_target, 0.02)
		"yank":      # leans back with the whole body
			tween.tween_property(self, "lunge", -0.34, 0.10).set_ease(Tween.EASE_OUT)
			tween.parallel().tween_property(self, "lean_target", Vector3(0, 0, 0.34), 0.02)
			tween.tween_interval(0.22)
			tween.tween_property(self, "lunge", 0.0, 0.25)
			tween.parallel().tween_property(self, "lean_target", Vector3.ZERO, 0.02)
		"sweep":     # rears up and slaps the water
			tween.tween_property(self, "lunge", -0.26, 0.15).set_ease(Tween.EASE_OUT)
			tween.parallel().tween_property(self, "lean_target", Vector3(0, 0.10, 0.5), 0.02)
			tween.tween_property(self, "lunge", 0.42, 0.08).set_ease(Tween.EASE_IN)
			tween.parallel().tween_property(self, "lean_target", Vector3(0, -0.04, -0.34), 0.02)
			tween.tween_property(self, "lunge", 0.0, 0.3)
			tween.parallel().tween_property(self, "lean_target", Vector3.ZERO, 0.12)
		"coil":      # a click beetle bends its back before it lets go
			tween.tween_property(self, "lean_target", Vector3(0, -0.10, 0.42), 0.12)
			tween.parallel().tween_property(self, "lunge", -0.10, 0.12)
			tween.tween_property(self, "lunge", 0.0, 0.05)
		"snap":
			tween.tween_property(self, "lean_target", Vector3(0, -0.10, -0.42), 0.02)
			tween.parallel().tween_property(self, "lunge", 0.22, 0.18)
			tween.tween_property(self, "lean_target", Vector3(0, 0.24, 0.80), 0.02)
			tween.tween_property(self, "lunge", 0.30, 0.05)
			tween.tween_interval(0.12)
			tween.tween_property(self, "lunge", 0.0, 0.24)
			tween.parallel().tween_property(self, "lean_target", Vector3.ZERO, 0.05)
		"spin":
			tween.tween_property(self, "yaw", yaw + TAU * 3.0, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
			tween.parallel().tween_property(self, "yaw_target", yaw + TAU * 3.0, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		"jaws":
			tween.tween_property(self, "jaw", 1.0, 0.12)
			tween.parallel().tween_property(self, "lunge", -0.16, 0.12)
			tween.tween_property(self, "lunge", 0.46, 0.09)
			tween.tween_property(self, "jaw", -0.25, 0.06)
			tween.tween_property(self, "lunge", 0.0, 0.24)
			tween.parallel().tween_property(self, "jaw", 0.0, 0.3)
		"scythe":
			tween.tween_property(self, "lean_target", Vector3(0, 0.12, 0.28), 0.02)
			tween.tween_interval(0.22)
			tween.tween_property(self, "arm_strike", 1.0, 0.09)
			tween.parallel().tween_property(self, "lunge", 0.42, 0.09)
			tween.parallel().tween_property(self, "lean_target", Vector3(0, 0, -0.30), 0.02)
			tween.tween_interval(0.10)
			tween.tween_property(self, "arm_strike", 0.0, 0.32)
			tween.parallel().tween_property(self, "lunge", 0.0, 0.32)
			tween.parallel().tween_property(self, "lean_target", Vector3.ZERO, 0.02)
		"sting":
			tween.tween_property(self, "lean_target", Vector3(0, 0.12, 0.6), 0.02)
			tween.tween_property(self, "arm_strike", 1.0, 0.16)
			tween.tween_property(self, "lunge", 0.62, 0.10)
			tween.tween_property(self, "lunge", 0.0, 0.24)
			tween.parallel().tween_property(self, "arm_strike", 0.0, 0.24)
			tween.parallel().tween_property(self, "lean_target", Vector3.ZERO, 0.02)
		_:
			tween.tween_property(self, "lunge", -0.20, 0.13).set_ease(Tween.EASE_OUT)
			tween.parallel().tween_property(self, "lean_target", Vector3(0, 0, -0.20), 0.02)
			tween.tween_property(self, "lunge", 0.50, 0.08).set_ease(Tween.EASE_IN)
			tween.parallel().tween_property(self, "lean_target", Vector3(0, 0.05, 0.42), 0.02)
			tween.tween_property(self, "lunge", 0.0, 0.26).set_trans(Tween.TRANS_BACK)
			tween.parallel().tween_property(self, "lean_target", Vector3.ZERO, 0.06)
	return tween

func recoil(direction: Vector3) -> void:
	var local := Basis(Vector3.UP, -yaw) * direction
	lean = Vector3(local.z * 0.45, 0.06, -local.x * 0.45)
	var tween := create_tween()
	tween.tween_property(self, "tremble", 1.0, 0.03)
	tween.tween_property(self, "tremble", 0.0, 0.3)

func cheer() -> void:
	elytra_target = 1.0
	var tween := create_tween()
	for index in 3:
		tween.tween_property(self, "lean_target", Vector3(0, 0.22, 0.32), 0.05)
		tween.tween_interval(0.16)
		tween.tween_property(self, "lean_target", Vector3.ZERO, 0.05)
		tween.tween_interval(0.12)
	tween.tween_callback(func(): elytra_target = 0.0)

func roll(points: Array) -> Tween:
	rolling = true
	body.visible = false
	var ball: MeshInstance3D = parts["Ball"]
	ball.visible = true
	var tween := create_tween()
	var spin := 0.0
	for index in range(1, points.size()):
		var from: Vector3 = points[index - 1]
		var to: Vector3 = points[index]
		var start := spin
		tween.tween_method(func(t: float):
			position = from.lerp(to, t)
			ball.transform = rest_pose["Ball"] * Transform3D(Basis(Vector3.BACK, -(start + t * 3.4)), Vector3.ZERO), 0.0, 1.0, 0.11)
		spin += 3.4
	tween.tween_callback(func():
		rolling = false
		body.visible = true
		ball.visible = false
		plant_all())
	return tween

func die(how: String) -> Tween:
	dead = true
	var tween := create_tween()
	if how == "water":
		tween.tween_property(self, "position:y", position.y - 1.1, 0.7).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(self, "lean_target", Vector3(0.5, 0, 0.7), 0.1)
	else:
		var from := position
		tween.tween_method(func(t: float):
			position = from + Vector3(0, sin(t * PI) * 0.65, 0)
			lean = Vector3(PI * t, 0.28 * t, 0.0)
			lean_target = lean, 0.0, 1.0, 0.36)
		tween.tween_interval(0.15)
		tween.tween_method(func(v): shader_value("dissolve", v), 0.0, 1.05, 0.65)
	tween.tween_callback(queue_free)
	return tween

# --- blown to pieces ---------------------------------------------------------

## Takes the beetle apart where it stands and throws the parts away from `from`.
func shatter(from: Vector3, power := 1.0) -> void:
	dead = true
	var groups: Array = []
	for leg in legs: groups.append([leg.femur, leg.tibia, leg.tarsus])
	for label in parts:
		if label not in ["Femur", "Tibia", "Tarsus", "Ball"]: groups.append([parts[label]])
	for child in get_children():
		if child is Node3D and child != rig and child not in meshes: child.visible = false
	var away := position - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.2 else Vector3.ZERO
	for group in groups:
		var shown: Array = group.filter(func(m): return m.is_visible_in_tree())
		if shown.is_empty(): continue
		var piece := Piece.new()
		var lead: MeshInstance3D = shown[0]
		var frame := lead.global_transform
		var box := lead.get_aabb()
		for mesh: MeshInstance3D in shown.slice(1):
			box = box.merge(frame.affine_inverse() * mesh.global_transform * mesh.get_aabb())
		piece.frame = Transform3D(frame.basis.orthonormalized(), frame * box.get_center())
		piece.half = box.size * 0.5 * frame.basis.get_scale()
		for mesh: MeshInstance3D in shown:
			piece.meshes.append(mesh)
			piece.offsets.append(piece.frame.affine_inverse() * mesh.global_transform)
		# Light parts fly far, the trunk only hops and rolls over.
		var bulk := clampf(piece.half.length() / (0.55 * size), 0.35, 1.5)
		var out := piece.frame.origin - position
		out.y = 0.0
		out = (out.normalized() * 0.9 + away * 1.1 + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))).limit_length(1.5)
		piece.velocity = (out * randf_range(1.5, 2.6) + Vector3.UP * randf_range(3.4, 5.4)) * power / sqrt(bulk)
		piece.spin = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(7.0, 15.0) / bulk
		pieces.append(piece)
	for piece in pieces:
		for mesh in piece.meshes: mesh.top_level = true
	scatter(0.0)

func scatter(delta: float) -> void:
	scattered += delta
	for piece in pieces:
		piece.velocity.y -= 12.0 * delta
		var at := piece.frame.origin + piece.velocity * delta
		var turn := piece.spin.length()
		var basis := piece.frame.basis
		if turn > 0.001: basis = Basis(piece.spin / turn, turn * delta) * basis
		var reach := absf(basis.x.y) * piece.half.x + absf(basis.y.y) * piece.half.y + absf(basis.z.y) * piece.half.z
		var floor_y: float = ground.call(at.x, at.z) + reach
		if at.y < floor_y:
			at.y = lerpf(at.y, floor_y, 0.5) if piece.bounces > 0 else floor_y
			if piece.velocity.y < -0.9:
				piece.bounces += 1
				if piece.bounces == 1: Sfx.play("step", 0.3, -9.0, randf_range(1.2, 1.7))
				piece.velocity *= Vector3(0.62, -0.38, 0.62)
				piece.spin *= 0.55
			else:
				piece.velocity = Vector3(piece.velocity.x, 0, piece.velocity.z) * exp(-delta * 6.0)
				# Comes to rest on its flat side instead of balancing on an edge.
				var thin := basis.x if piece.half.x <= minf(piece.half.y, piece.half.z) else (basis.y if piece.half.y <= piece.half.z else basis.z)
				piece.spin = thin.cross(Vector3.UP * (1.0 if thin.y >= 0.0 else -1.0)) * 6.0
		piece.frame = Transform3D(basis.orthonormalized(), at)
		for index in piece.meshes.size(): piece.meshes[index].global_transform = piece.frame * piece.offsets[index]
	if scattered > 2.3: shader_value("dissolve", (scattered - 2.3) / 0.7 * 1.05)
	if scattered > 3.0: queue_free()

func coat() -> Color:
	return Color(LIVERY[kind][side].base if LIVERY.has(kind) else PAINT[kind].base)
