class_name BoardTerrain
extends Node3D
## Organic height field grown over the hex cells, plus decoration and overlays.

const STEP := 0.46
const HALF := Vector2(13.5, 10.0)
const RES := 0.105
const DECOR := ["grass", "grass_tall", "clover", "clover_b", "pebble", "rock_b", "mushroom", "daisy", "dryleaf", "twig"]

var battle: Battle
var warp := FastNoiseLite.new()
var rough := FastNoiseLite.new()
var material := ShaderMaterial.new()
var water := ShaderMaterial.new()
var map_image := Image.create(32, 16, false, Image.FORMAT_RGBA8)
var mark_image := Image.create(32, 16, false, Image.FORMAT_RGBA8)
var map_texture: ImageTexture
var mark_texture: ImageTexture
var heights := PackedFloat32Array()
var columns := 0
var rows := 0
var sampled := []
var level_cache := {}
var lines := BoardLines.new()
var bank := 0.62          # how mossy the ground around the board is

static var texture_cache := {}

## How each biome looks. `fade` takes the colour out of the soil before `soil` tints it,
## `snow` powders level ground, `green` tints moss, the rest colours leaves and light.
const LOOKS := {
	"yard": {"soil": Color(1, 1, 1), "fade": 0.0, "snow": 0.0, "green": Color(1, 1, 1), "root": Color(0.05, 0.10, 0.02), "tip": Color(0.36, 0.52, 0.12),
		"sun": Color("ffe2b0"), "power": 2.3, "sky": Color(0.8, 0.8, 0.8), "motes": Color(1.0, 0.85, 0.5, 0.55)},
	"pond": {"soil": Color(0.60, 0.72, 0.62), "fade": 0.25, "snow": 0.0, "green": Color(0.80, 1.05, 0.95), "root": Color(0.03, 0.11, 0.05), "tip": Color(0.24, 0.50, 0.20),
		"sun": Color("fff0d2"), "power": 2.1, "sky": Color(0.70, 0.84, 0.88), "motes": Color(0.8, 0.95, 0.8, 0.5)},
	"stump": {"soil": Color(0.95, 0.60, 0.34), "fade": 0.1, "snow": 0.0, "green": Color(1.05, 0.95, 0.70), "root": Color(0.09, 0.09, 0.02), "tip": Color(0.50, 0.44, 0.10),
		"sun": Color("ffcf90"), "power": 2.3, "sky": Color(0.88, 0.74, 0.58), "motes": Color(1.0, 0.75, 0.4, 0.55)},
	"sand": {"soil": Color(3.3, 2.45, 1.45), "fade": 0.75, "snow": 0.0, "green": Color(1.35, 1.15, 0.65), "root": Color(0.16, 0.15, 0.05), "tip": Color(0.62, 0.58, 0.26),
		"sun": Color("fff0cf"), "power": 2.0, "sky": Color(0.98, 0.90, 0.74), "motes": Color(1.0, 0.92, 0.7, 0.5)},
	"frost": {"soil": Color(0.85, 0.95, 1.15), "fade": 0.7, "snow": 1.0, "green": Color(0.75, 1.0, 1.10), "root": Color(0.10, 0.16, 0.14), "tip": Color(0.60, 0.74, 0.74),
		"sun": Color("e2ecff"), "power": 1.75, "sky": Color(0.66, 0.80, 1.0), "motes": Color(0.95, 0.98, 1.0, 0.9)},
	"embers": {"soil": Color(0.40, 0.36, 0.36), "fade": 0.85, "snow": 0.0, "green": Color(0.62, 0.58, 0.48), "root": Color(0.06, 0.05, 0.03), "tip": Color(0.32, 0.27, 0.14),
		"sun": Color("ffb27a"), "power": 1.9, "sky": Color(0.62, 0.42, 0.34), "motes": Color(1.0, 0.45, 0.12, 0.95)},
}

## Cached: 2D draw commands keep only the RID, so somebody has to own the texture.
static func load_texture(label: String) -> Texture2D:
	if texture_cache.has(label):
		return texture_cache[label]
	for ending in [".jpg", ".png"]:
		var path: String = "res://game/assets/textures/" + label + ending
		if ResourceLoader.exists(path):
			texture_cache[label] = load(path)
			return texture_cache[label]
	return null

func build(state: Battle, biome: String, scenery_seed: int) -> void:
	battle = state
	bank = {"sand": 0.22, "embers": 0.45}.get(biome, 0.62)
	warp.seed = scenery_seed
	warp.frequency = 0.55
	rough.seed = scenery_seed + 9
	rough.frequency = 0.9
	rough.fractal_octaves = 4
	material.shader = preload("res://game/shaders/terrain.gdshader")
	for label in ["soil", "soil_n", "moss", "moss_n", "cliff", "cliff_n"]:
		material.set_shader_parameter(label, load_texture(label))
	var look: Dictionary = LOOKS[biome]
	material.set_shader_parameter("soil_tint", Vector3(look.soil.r, look.soil.g, look.soil.b))
	material.set_shader_parameter("moss_tint", Vector3(look.green.r, look.green.g, look.green.b))
	material.set_shader_parameter("fade", look.fade)
	material.set_shader_parameter("snow", look.snow)
	var leaf := Props.surface("Leaf") as ShaderMaterial
	leaf.set_shader_parameter("root", look.root)
	leaf.set_shader_parameter("tip", look.tip)
	map_texture = ImageTexture.create_from_image(map_image)
	mark_texture = ImageTexture.create_from_image(mark_image)
	material.set_shader_parameter("board_map", map_texture)
	material.set_shader_parameter("board_mark", mark_texture)
	grow()
	add_water()
	decorate(biome, scenery_seed)
	lines.terrain = self
	add_child(lines)
	clear_overlay()

func cell_height(cell: Vector2i) -> float:
	if battle.cells.has(cell):
		var data: Dictionary = battle.cells[cell]
		return data.h * STEP - (0.52 if data.t == "water" else 0.0)
	var at := Hex.to_world(cell)
	var back := clampf(-at.y - 3.0, 0.0, 6.0)
	return STEP * 1.0 + rough.get_noise_2d(at.x * 0.3, at.y * 0.3) * 0.9 + back * 0.16 - clampf(at.y - 4.0, 0.0, 6.0) * 0.22

## Returns height, moss, wet, sap, hole, ice, coals.
func sample(x: float, z: float) -> Array:
	var wx := x + warp.get_noise_2d(x, z) * 0.11
	var wz := z + warp.get_noise_2d(x + 40.0, z) * 0.11
	var p := Vector2(wx, wz)
	var home := Hex.from_world(p)
	var total := 0.0
	var h := 0.0
	var moss := 0.0
	var wet := 0.0
	var sap := 0.0
	var hole := 0.0
	var ice := 0.0
	var coal := 0.0
	for index in 7:
		var cell := home if index == 6 else home + Hex.DIRS[index]
		var weight := exp(-7.5 * p.distance_to(Hex.to_world(cell)))
		weight *= weight
		total += weight
		h += level_cache[cell] * weight
		if battle.cells.has(cell):
			match battle.cells[cell].t:
				"moss": moss += weight
				"water": wet += weight
				"sap": sap += weight
				"burrow": hole += weight
				"ice": ice += weight
			if battle.cells[cell].fire > 50: coal += weight
		else:
			moss += weight * bank
	h /= total
	moss /= total
	wet = clampf(wet / total * 1.6, 0.0, 1.0)
	sap /= total
	hole /= total
	ice /= total
	coal /= total
	h += rough.get_noise_2d(x * 1.6, z * 1.6) * 0.075 * (1.0 - ice * 0.9) + coal * rough.get_noise_2d(x * 5.0, z * 5.0) * 0.16 - ice * 0.05 + moss * 0.05 - sap * 0.03
	var dark := 0.0
	if hole > 0.05:
		var center := Vector2(x, z).distance_to(Hex.to_world(Hex.from_world(Vector2(x, z))))
		if battle.cells.get(Hex.from_world(Vector2(x, z)), {}).get("t", "") == "burrow":
			h += 0.20 * exp(-pow((center - 0.56) / 0.13, 2.0))
			h -= 0.75 * (1.0 - smoothstep(0.24, 0.46, center))
			dark = 1.0 - smoothstep(0.26, 0.47, center)
	return [h, moss, wet, sap, dark, ice, coal]

func sample_row(j: int) -> void:
	var row := []
	row.resize(columns)
	for i in columns:
		row[i] = sample(i * RES - HALF.x, j * RES - HALF.y)
	sampled[j] = row

func grow() -> void:
	columns = int(HALF.x * 2.0 / RES) + 1
	rows = int(HALF.y * 2.0 / RES) + 1
	heights.resize(columns * rows)
	# Rows are independent, so they are sampled on all cores.
	for r in range(-14, 15):
		for q in range(-20, 21):
			level_cache[Vector2i(q, r)] = cell_height(Vector2i(q, r))
	sampled.resize(rows)
	var job := WorkerThreadPool.add_group_task(sample_row, rows, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(job)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var tangents := PackedFloat32Array()
	var extra := PackedVector2Array()
	extra.resize(columns * rows)
	var indices := PackedInt32Array()
	vertices.resize(columns * rows)
	normals.resize(columns * rows)
	colors.resize(columns * rows)
	for j in rows:
		for i in columns:
			var x := i * RES - HALF.x
			var z := j * RES - HALF.y
			var s: Array = sampled[j][i]
			var k := j * columns + i
			heights[k] = s[0]
			vertices[k] = Vector3(x, s[0], z)
			colors[k] = Color(s[1], s[2], s[3], s[4])
			extra[k] = Vector2(s[5], s[6])
	tangents.resize(columns * rows * 4)
	indices.resize((columns - 1) * (rows - 1) * 6)
	var slot := 0
	for j in rows:
		for i in columns:
			var k := j * columns + i
			var left := heights[k - 1] if i > 0 else heights[k]
			var right := heights[k + 1] if i < columns - 1 else heights[k]
			var up := heights[k - columns] if j > 0 else heights[k]
			var down := heights[k + columns] if j < rows - 1 else heights[k]
			normals[k] = Vector3(left - right, RES * 2.0, up - down).normalized()
			tangents[k * 4] = 1.0
			tangents[k * 4 + 3] = 1.0
			if i < columns - 1 and j < rows - 1:
				indices[slot] = k; indices[slot + 1] = k + 1; indices[slot + 2] = k + columns
				indices[slot + 3] = k + 1; indices[slot + 4] = k + columns + 1; indices[slot + 5] = k + columns
				slot += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = extra
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	add_child(instance)

func height_at(x: float, z: float) -> float:
	var u := clampf((x + HALF.x) / RES, 0.0, columns - 1.001)
	var v := clampf((z + HALF.y) / RES, 0.0, rows - 1.001)
	var i := int(u)
	var j := int(v)
	var fu := u - i
	var fv := v - j
	var k := j * columns + i
	return lerpf(lerpf(heights[k], heights[k + 1], fu), lerpf(heights[k + columns], heights[k + columns + 1], fu), fv)

## Standing height: burrow mouths would otherwise swallow the feet.
func stand_height(x: float, z: float) -> float:
	var h := height_at(x, z)
	var cell := Hex.from_world(Vector2(x, z))
	if battle != null and battle.cells.has(cell):
		var data: Dictionary = battle.cells[cell]
		if data.t == "burrow":
			return maxf(h, data.h * STEP + 0.03)
		if data.t == "water" and data.bridge:
			return maxf(h, data.h * STEP - 0.10)
		if data.t == "water": return maxf(h, -0.30)     # swimmers float, the rest goes under
	return h

func add_water() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.set_tangent(Plane(1, 0, 0, 1))
	for cell in battle.cells:
		if battle.cells[cell].t == "water":
			var center := Hex.to_world(cell)
			for k in 6:
				var a := Vector2.from_angle(PI / 6.0 + k * PI / 3.0)
				var b := Vector2.from_angle(PI / 6.0 + (k + 1) * PI / 3.0)
				for corner in [Vector2.ZERO, a, b]:
					var at: Vector2 = center + corner * 1.22
					tool.set_uv(at)
					tool.add_vertex(Vector3(at.x, 0, at.y))
	water.shader = preload("res://game/shaders/water.gdshader")
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.as_normal_map = true
	noise.bump_strength = 6.0
	noise.noise = FastNoiseLite.new()
	noise.noise.frequency = 0.02
	water.set_shader_parameter("ripple", noise)
	water.set_shader_parameter("board_map", map_texture)
	water.set_shader_parameter("board_mark", mark_texture)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = water
	node.position = Vector3(0, -0.13, 0)
	add_child(node)

func decorate(biome: String, scenery_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = scenery_seed
	var batches := {}
	for label in DECOR:
		batches[label] = []
	for tries in 1500:
		var at := Vector2(rng.randf_range(-13, 13), rng.randf_range(-9.6, 8.5))
		var cell := Hex.from_world(at)
		var inside := battle.cells.has(cell)
		var edge := 99.0
		if not inside:
			for dir in 6:
				if battle.cells.has(cell + Hex.DIRS[dir]):
					edge = 1.0
		var pick := ""
		var size := 1.0
		if inside:
			var tile: String = battle.cells[cell].t
			var rim := at.distance_to(Hex.to_world(cell))
			if rim < 0.62 or tile in ["water", "burrow", "sap", "ice"] or battle.cells[cell].fire > 0:
				continue
			if rng.randf() < 0.45:
				continue
			pick = ["grass", "pebble", "pebble", "clover"][rng.randi_range(0, 3)] if tile == "moss" else ["pebble", "pebble", "grass"][rng.randi_range(0, 2)]
			size = rng.randf_range(0.16, 0.34)
		else:
			var front := at.y > 5.0
			var roll := rng.randf()
			if front:
				pick = "clover" if roll < 0.25 else ("pebble" if roll < 0.55 else "grass")
				size = rng.randf_range(0.35, 0.7)
				if edge < 2.0: size *= 0.5
			elif edge < 2.0:
				pick = ["grass", "clover", "clover_b", "pebble", "rock_b"][rng.randi_range(0, 4)]
				size = rng.randf_range(0.5, 0.95)
				if pick == "rock_b": size *= 1.1
			else:
				pick = ["grass_tall", "grass_tall", "grass", "clover_b", "clover", "daisy", "mushroom", "rock_b"][rng.randi_range(0, 7)]
				size = rng.randf_range(0.8, 1.5)
				if pick in ["grass_tall", "daisy"]:
					if at.y > -5.5 and absf(at.x) < 9.8: size *= 0.55
				if pick == "daisy" and rng.randf() < 0.6: continue
				if pick == "mushroom" and biome != "stump" and rng.randf() < 0.5: continue
		match biome:      # what grows where
			"sand":
				if pick in ["clover", "clover_b", "mushroom", "daisy"]: pick = "pebble"
				elif pick in ["grass", "grass_tall"] and rng.randf() < 0.55: continue
				if pick in ["pebble", "rock_b"] and rng.randf() < 0.4: continue
			"embers":
				if pick in ["clover", "clover_b", "daisy", "mushroom"]: pick = "pebble" if rng.randf() < 0.6 else "twig"
				elif pick in ["grass", "grass_tall"] and rng.randf() < 0.6: continue
				if pick == "twig": size *= 0.6
			"frost":
				if pick in ["daisy", "mushroom"]: continue
			"pond":
				if pick == "mushroom": pick = "grass_tall"
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size)
		batches[pick].append(Transform3D(basis, Vector3(at.x, height_at(at.x, at.y) - 0.03 * size, at.y)))
	for landmark in [["dryleaf", Vector2(-7.6, 5.4), 1.25], ["dryleaf", Vector2(8.6, -5.6), 1.4], ["twig", Vector2(5.2, 6.3), 1.1], ["twig", Vector2(-6.5, -6.4), 1.5]]:
		var at: Vector2 = landmark[1]
		batches[landmark[0]].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * landmark[2]), Vector3(at.x, height_at(at.x, at.y) + 0.02, at.y)))
	for label in batches:
		var scene := (load("res://game/assets/models/%s.glb" % label) as PackedScene).instantiate()
		var source := scene.find_child("Body", true, false) as MeshInstance3D
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		var mesh := source.mesh.duplicate() as ArrayMesh
		for index in mesh.get_surface_count():
			mesh.surface_set_material(index, Props.surface(mesh.surface_get_material(index).resource_name))
		multi.mesh = mesh
		multi.instance_count = batches[label].size()
		for index in batches[label].size():
			multi.set_instance_transform(index, batches[label][index])
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		add_child(node)
		scene.free()

# --- overlays ----------------------------------------------------------------

func pixel(cell: Vector2i) -> Vector2i:
	return cell + Vector2i(16, 8)

func clear_overlay() -> void:
	map_image.fill(Color(0, 0, 0, 0))
	mark_image.fill(Color(0, 0, 0, 0))
	for cell in battle.cells:
		mark_image.set_pixelv(pixel(cell), Color(1, 0, 0, 0))

func mark(cells: Array, channel: int, on_marks := false, value := 1.0) -> void:
	var image := mark_image if on_marks else map_image
	for cell in cells:
		if battle.cells.has(cell):
			var at := pixel(cell)
			var color := image.get_pixelv(at)
			color[channel] = value
			image.set_pixelv(at, color)

func push_overlay() -> void:
	lines.clear()
	map_texture.update(map_image)
	mark_texture.update(mark_image)

func fade_overlay(strength: float) -> void:
	lines.fade(strength)
	for one in [material, water]: one.set_shader_parameter("overlay_strength", strength)
