class_name BoardLines
extends Node3D
## Outlines of areas and the ring under the mouse, laid over the ground as real
## ribbons. Painted into the soil they vanished on every slope.

const APOTHEM := 0.8660254
const STEPS := 7
var terrain: BoardTerrain
var layers := {}

static func paint(color: Color, strength := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/shaders/line.gdshader")
	m.render_priority = 2
	m.set_shader_parameter("tint", light(color))
	m.set_shader_parameter("strength", strength)
	return m

static func light(color: Color) -> Vector3:
	var c := color.srgb_to_linear()
	return Vector3(c.r, c.g, c.b) * 1.15

## A flat ring that follows a creature.
static func hoop(radius: float, width: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 64:
		var a := Vector2.from_angle(i * TAU / 64)
		var b := Vector2.from_angle((i + 1) * TAU / 64)
		quad(tool, [a * (radius - width * 0.5), a * (radius + width * 0.5), b * (radius - width * 0.5), b * (radius + width * 0.5)].map(func(p): return Vector3(p.x, 0.0, p.y)))
	return tool.commit()

static func quad(tool: SurfaceTool, p: Array) -> void:
	for i in [0, 1, 2, 2, 1, 3]:
		tool.set_uv(Vector2(0.0, i % 2))
		tool.add_vertex(p[i])

func layer(label: String) -> MeshInstance3D:
	if not layers.has(label):
		var node := MeshInstance3D.new()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.material_override = paint(Color.WHITE)
		# Whatever a taller step hides still shows through faintly: the outline stays closed.
		var ghost := ShaderMaterial.new()
		ghost.shader = Shader.new()
		ghost.shader.code = preload("res://game/shaders/line.gdshader").code.replace("depth_draw_never,", "depth_draw_never, depth_test_disabled,")
		ghost.render_priority = 1
		node.material_override.next_pass = ghost
		add_child(node)
		layers[label] = node
	return layers[label]

func level(cell: Vector2i, p: Vector2) -> float:
	var data: Dictionary = terrain.battle.cells[cell]
	if data.t == "water": return maxf(-0.10, terrain.height_at(p.x, p.y) + 0.03)
	var flat: float = data.h * BoardTerrain.STEP
	return clampf(terrain.height_at(p.x, p.y), flat, flat + 0.05) + 0.045

## Outline of a set of cells, `inset` inside their border.
func outline(label: String, cells: Array, inset: float, width: float, color: Color, strength := 1.0) -> void:
	var node := layer(label)
	var inside := {}
	for cell in cells:
		if terrain.battle.cells.has(cell): inside[cell] = true
	node.visible = not inside.is_empty()
	if inside.is_empty(): return
	for pass_by in [[node.material_override, strength], [node.material_override.next_pass, strength * 0.38]]:
		pass_by[0].set_shader_parameter("tint", light(color))
		pass_by[0].set_shader_parameter("strength", pass_by[1])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cell in inside:
		var middle := Hex.to_world(cell)
		for d in 6:
			if inside.has(Hex.neighbor(cell, d)): continue
			var ends := [corner(inside, cell, middle, d, -1, inset, width), corner(inside, cell, middle, d, 1, inset, width)]
			var before: Array = []
			for i in STEPS + 1:
				var t := float(i) / STEPS
				var a: Vector2 = ends[0][0].lerp(ends[1][0], t)
				var b: Vector2 = ends[0][1].lerp(ends[1][1], t)
				var y := level(cell, (a + b) * 0.5)
				var here := [Vector3(a.x, y, a.y), Vector3(b.x, y, b.y)]
				if not before.is_empty(): quad(tool, before + here)
				before = here
			# The line goes on in the next cell, which may lie higher or lower.
			var next := Hex.neighbor(cell, d + 1)
			if inside.has(next):
				var y := level(next, Vector2(before[0].x + before[1].x, before[0].z + before[1].z) * 0.5)
				if absf(y - before[0].y) > 0.01:
					quad(tool, before + [Vector3(before[0].x, y, before[0].z), Vector3(before[1].x, y, before[1].z)])
	node.mesh = tool.commit()

## Both rims of the line where edge `d` meets the next (+1) or previous (-1) one.
func corner(inside: Dictionary, cell: Vector2i, middle: Vector2, d: int, way: int, inset: float, width: float) -> Array:
	var out := Hex.to_world(Hex.neighbor(cell, d))
	var third := Hex.to_world(Hex.neighbor(cell, d + way))
	var tip := (middle + out + third) / 3.0
	var turn := (tip - out).normalized() if inside.has(Hex.neighbor(cell, d + way)) else (middle - tip).normalized()
	return [tip + turn * (inset + width * 0.5) / APOTHEM, tip + turn * (inset - width * 0.5) / APOTHEM]

func clear() -> void:
	for label in layers: layers[label].visible = false

func fade(strength: float) -> void: visible = strength > 0.5
