extends SceneTree
## Paints the racing liveries. All sponsors are invented for the game.
## Godot --path . -s res://game/source/build_liveries.gd     then --import
## Sheet: x 0..1216 elytra from rear to front, 1216..2048 pronotum;
## y runs from the left rim over the seam (640) to the right rim.

const SIZE := Vector2i(2048, 1280)
const ELYTRA := Rect2(0, 0, 1216, 1280)
const SHIELD := Rect2(1216, 0, 832, 1280)

func _initialize() -> void: call_deferred("run")
func run() -> void:
	var only := OS.get_environment("ONLY").split(",", false)
	for kind in Defs.HEROES:
		if not only.is_empty() and kind not in only: continue
		for side in 2:
			var port := SubViewport.new()
			port.size = SIZE
			port.transparent_bg = true
			port.msaa_2d = Viewport.MSAA_4X
			port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(port)
			var sheet := Sheet.new()
			sheet.kind = kind
			sheet.side = side
			port.add_child(sheet)
			for i in 3: await process_frame
			await RenderingServer.frame_post_draw
			port.get_texture().get_image().save_png("res://game/assets/textures/livery_%s_%d.png" % [kind, side])
			port.queue_free()
	print("LIVERIES DONE")
	quit()

class Sheet extends Node2D:
	var kind := ""
	var side := 0
	var ink := Color("121214")
	var white := Color("f4f1e8")
	func pick(warm: String, cool: String) -> Color: return Color(warm if side == 0 else cool)
	## The second player faces left, so everything is turned to read from the camera.
	func region(area: Rect2) -> void:
		if side == 0: draw_set_transform(Vector2.ZERO)
		else: draw_set_transform(area.get_center() * 2.0, PI)
	func word(at: Vector2, text: String, size: int, color: Color, font := "title", wide := 1.0) -> void:
		var w := Ui.wide(text, size, font)
		var base := Transform2D(0.0, Vector2(wide, 1.0), 0.0, at)
		var turn := Transform2D() if side == 0 else Transform2D(PI, center * 2.0)
		draw_set_transform_matrix(turn * base)
		Ui.text(self, Vector2(-w * 0.5, size * 0.35), text, size, color, font)
		draw_set_transform_matrix(turn)
	var center := Vector2.ZERO
	func panel(at: Vector2, size: Vector2, color: Color) -> void:
		Ui.fill(self, Rect2(at - size * 0.5, size), color, 10)
	func slashes(area: Rect2, color: Color, back: Color, step: float, lean: float) -> void:
		draw_rect(area, back)
		var x := area.position.x - absf(lean) - step
		while x < area.end.x + absf(lean):
			var shape := PackedVector2Array([Vector2(x, area.position.y), Vector2(x + step * 0.5, area.position.y), Vector2(x + step * 0.5 + lean, area.end.y), Vector2(x + lean, area.end.y)])
			for piece in Geometry2D.intersect_polygons(shape, PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])):
				draw_colored_polygon(piece, color)
			x += step
	## Stencil number: heavy digits with a cut through the middle.
	func number(at: Vector2, text: String, size: int, color: Color, outline := Color.TRANSPARENT) -> void:
		if outline.a > 0.0:
			for i in 16: word(at + Vector2.from_angle(i * TAU / 16) * size * 0.055, text, size, outline, "title", 1.25)
		word(at, text, size, color, "title", 1.25)
	func band(points: Array, width: float, color: Color) -> void:
		var line := PackedVector2Array()
		for i in 41:
			var t := i / 40.0
			line.append(points[0].bezier_interpolate(points[1], points[2], points[3], t))
		draw_polyline(line, color, width, true)
	func _draw() -> void:
		center = ELYTRA.get_center()
		region(ELYTRA)
		match kind:
			"rhino":
				slashes(Rect2(0, 0, 1216, 628), pick("f7b512", "f2f4f2"), pick("14181f", "0f3c63"), 250, 330)
				word(Vector2(700, 790), "SMALT", 190, pick("f4f1e8", "f4f1e8"), "title", 1.2)
				word(Vector2(700, 930), "ZAHRADNÍ TÝM", 74, pick("f7b512", "bfe2ff"), "head", 1.2)
				panel(Vector2(520, 1056), Vector2(330, 118), pick("d8281c", "f2f4f2"))
				word(Vector2(520, 1056), "MÍZA 98", 92, pick("f4f1e8", "0f3c63"))
				word(Vector2(860, 1056), "BANG!", 104, pick("f7b512", "f2f4f2"))
			"stag":
				slashes(Rect2(0, 0, 1216, 640), pick("d4281f", "f1f3f5"), pick("f3efe6", "1c357c"), 262, 300)
				slashes(Rect2(0, 640, 1216, 640), pick("d4281f", "f1f3f5"), pick("f3efe6", "1c357c"), 262, -300)
				# The stripes meet at the seam in a chevron, like a barrier.
			"bombardier":
				var tones := [pick("d6251d", "16306e"), pick("f07a16", "2467c4"), pick("f9bf1c", "62b4f0")]
				for i in 3:
					var y := 700.0 + i * 74.0
					band([Vector2(-40, y + 250), Vector2(420, y + 250), Vector2(620, y), Vector2(1260, y)], 76, tones[i])
					band([Vector2(-40, 1280 - y - 250), Vector2(420, 1280 - y - 250), Vector2(620, 1280 - y), Vector2(1260, 1280 - y)], 76, tones[i])
				draw_circle(Vector2(1216, 640), 150, ink, true, -1.0, true)
				word(Vector2(420, 760), "TŘESK", 170, ink, "title", 1.15)
				word(Vector2(860, 1060), "PRSKAVKA", 108, pick("16306e", "16306e"), "title", 1.15)
				word(Vector2(420, 470), "SMALT", 130, ink, "title", 1.15)
				panel(Vector2(860, 250), Vector2(260, 130), pick("d6251d", "2467c4"))
				word(Vector2(860, 250), "08", 130, white, "title", 1.2)
			"scout":
				var bolt := PackedVector2Array([Vector2(120, 720), Vector2(640, 480), Vector2(610, 620), Vector2(1190, 320), Vector2(800, 270), Vector2(840, 140), Vector2(420, 380), Vector2(470, 270)])
				var rim := PackedVector2Array()
				for q in Geometry2D.offset_polygon(bolt, 26, Geometry2D.JOIN_MITER)[0]: rim.append(q)
				draw_colored_polygon(rim, ink)
				draw_colored_polygon(bolt, pick("ffc51f", "f4f1e8"))
				number(Vector2(800, 930), "71", 400, pick("ffc51f", "f4f1e8"), ink)
				word(Vector2(330, 900), "SVIŽNÍK", 96, white, "head", 1.15)
				word(Vector2(1010, 480), "BANG!", 100, white, "title", 1.15)
			"dung":
				# Two cream lanes over the back and a roundel, like an old endurance racer.
				for s in [-1, 1]: draw_rect(Rect2(0, 640 + s * 92 - 46, 1216, 92), pick("ecdfb9", "e8ecf7"))
				for s in [-1, 1]: draw_rect(Rect2(0, 640 + s * 168 - 8, 1216, 16), pick("e08a1c", "8fc4ff"))
				draw_circle(Vector2(720, 990), 176, pick("ecdfb9", "e8ecf7"), true, -1.0, true)
				number(Vector2(720, 990), "58", 250, ink)
				word(Vector2(300, 960), "VALÍME", 116, pick("ecdfb9", "e8ecf7"), "title", 1.15)
				word(Vector2(300, 1060), "OD PRAVĚKU", 54, pick("e08a1c", "8fc4ff"), "bold")
				word(Vector2(620, 330), "KOULE", 150, pick("ecdfb9", "e8ecf7"), "title", 1.15)
			"diver":
				# The pale rim is real: great diving beetles wear it too.
				for s in [-1, 1]:
					draw_rect(Rect2(0, 640 + s * 545 - 95, 1216, 190), pick("f0b01e", "5fd0ee"))
					draw_rect(Rect2(0, 640 + s * 425 - 12, 1216, 24), white)
				draw_rect(Rect2(0, 0, 90, 1280), pick("f0b01e", "5fd0ee"))
				number(Vector2(860, 850), "20", 270, white)
				word(Vector2(420, 830), "HLUBINA", 140, white, "title", 1.15)
				word(Vector2(420, 940), "BEZ KYSLÍKU", 62, pick("f0b01e", "5fd0ee"), "bold")
				word(Vector2(560, 440), "SMALT", 140, white, "title", 1.15)
			"ladybird":
				# Seven spots; two of them carry the number.
				for p in [Vector2(860, 330), Vector2(500, 390), Vector2(260, 160)]:
					for s in [-1, 1]:
						var rim: float = 640.0 + s * p.y
						draw_circle(Vector2(p.x, rim), 128 if p.x != 260 else 92, pick("121214", "0f2350"), true, -1.0, true)
				draw_circle(Vector2(1190, 640), 150, pick("121214", "0f2350"), true, -1.0, true)
				number(Vector2(860, 970), "7", 190, white)
				number(Vector2(860, 310), "7", 190, white)
				word(Vector2(560, 1165), "PRVNÍ POMOC", 74, white, "bold")
			"click":
				var dark := pick("121214", "17407f")
				for s in [-1, 1]:
					var blade := PackedVector2Array([Vector2(1216, 640 + s * 60), Vector2(1216, 640 + s * 150), Vector2(700, 640 + s * 235), Vector2(760, 640 + s * 300), Vector2(0, 640 + s * 470), Vector2(0, 640 + s * 330), Vector2(520, 640 + s * 210), Vector2(460, 640 + s * 150)])
					draw_colored_polygon(blade, dark)
				draw_rect(Rect2(0, 0, 150, 1280), dark)
				number(Vector2(960, 1010), "88", 280, pick("f6efe0", "17407f"))
				word(Vector2(520, 1130), "LUP!", 190, pick("f7b81c", "e4521a"), "title", 1.2)
				word(Vector2(760, 250), "BANG!", 150, pick("f6efe0", "17407f"), "title", 1.15)
		center = SHIELD.get_center()
		region(SHIELD)
		var c := SHIELD.get_center()
		match kind:
			"rhino":
				number(c + Vector2(-90, 300), "235", 220, white)
				word(c + Vector2(-90, 425), "NEŠLAPAT", 58, white, "bold")
				number(c + Vector2(-90, -300), "235", 230, white)
			"stag":
				number(c + Vector2(-40, 30), "32", 370, pick("16130f", "f4f1e8"))
				word(c + Vector2(-40, 215), "POZOR, ŠTÍPE", 54, pick("16130f", "f4f1e8"), "bold")
			"bombardier":
				draw_rect(SHIELD.grow(4), ink)
				for s in [-1, 1]:
					var blot := PackedVector2Array()
					for i in 28:
						var a := i * TAU / 28
						blot.append(c + Vector2(40 + cos(a) * 250 * (1.0 + 0.16 * sin(a * 3.0)), s * 480 + sin(a) * 150 * (1.0 + 0.2 * cos(a * 2.0))))
					draw_colored_polygon(blot, white)
			"scout":
				word(c + Vector2(-30, 0), "RYCHLE", 140, pick("ffc51f", "f4f1e8"), "title", 1.2)
				for s in [-1, 1]: draw_rect(Rect2(c + Vector2(-416, s * 260 - 24), Vector2(832, 48)), pick("ffc51f", "f4f1e8"))
			"dung":
				for s in [-1, 1]: draw_rect(Rect2(c.x - 416, 640 + s * 92 - 46, 832, 92), pick("ecdfb9", "e8ecf7"))
				word(c + Vector2(-60, 330), "KULIČKA", 110, pick("ecdfb9", "e8ecf7"), "title", 1.15)
				word(c + Vector2(-60, -330), "BANG!", 120, pick("e08a1c", "8fc4ff"), "title", 1.15)
			"diver":
				for s in [-1, 1]: draw_rect(Rect2(c.x - 416, 640 + s * 520 - 120, 832, 240), pick("f0b01e", "5fd0ee"))
				number(c + Vector2(-60, 0), "20", 250, white)
			"ladybird":
				draw_rect(SHIELD.grow(4), pick("121214", "0f2350"))
				for s in [-1, 1]: draw_circle(c + Vector2(90, s * 390), 170, white, true, -1.0, true)
				word(c + Vector2(-60, 0), "SMALT", 130, white, "title", 1.15)
			"click":
				draw_rect(Rect2(c.x - 416, 560, 832, 160), pick("121214", "17407f"))
				number(c + Vector2(-60, 320), "88", 240, pick("f6efe0", "17407f"))
				number(c + Vector2(-60, -320), "88", 240, pick("f6efe0", "17407f"))
