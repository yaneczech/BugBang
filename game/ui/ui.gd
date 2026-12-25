class_name Ui
## The visual language: enamel sign plates and pages of an insect atlas.
## Yellow is yours, red is a threat. Everything else is ink on paper or paper on ink.

const INK := Color("16150f")
const PAPER := Color("f4ead2")
const SHELL := Color("e4d8ba")      # quiet fill on paper
const LINE := Color("cdbf9d")       # hairline on paper
const QUIET := Color("665a42")      # secondary text on paper
const MUTED := Color("bfb396")      # secondary text on ink
const GOLD := Color("ffc21a")
const RED := Color("ff4a2a")
const BRICK := Color("cf3414")      # red with enough contrast for text on paper
const SKY := Color("5cb2f2")        # the second player of a duel
const SIDES := [GOLD, SKY]
const SIDE_NAMES := ["žlutí", "modří"]
const EDGE := 128.0                 # outer margin of every full screen

static var fonts := {}
static var loose: RegEx
static var box := StyleBoxFlat.new()
static var haze: GradientTexture2D

## body and bold for reading, head and title for the sign-plate voice of the game,
## name is title for sizes where letters set tight would touch, such as names of beetles,
## latin only for species names, as an atlas would set them.
static func font(kind := "body") -> Font:
	if fonts.is_empty():
		# Both families travel with the game (SIL OFL), so every platform looks the same.
		for entry in [["body", "Sansation-Regular", 0, 5], ["bold", "Sansation-Bold", 0, 5], ["head", "SairaCondensed-ExtraBold", 1, 0],
				["title", "SairaCondensed-Black", 0, 0], ["name", "SairaCondensed-Black", 1, 0], ["latin", "Sansation-Italic", 0, 5]]:
			var face: FontFile = load("res://game/assets/fonts/%s.ttf" % entry[1])
			face.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			face.hinting = TextServer.HINTING_NONE
			face.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER
			var cut := FontVariation.new()
			cut.base_font = face
			cut.spacing_glyph = entry[2]
			cut.spacing_bottom = entry[3]      # Sansation is set tight; paragraphs need air
			# Stylistic set 2: a plain k instead of the one that reads like a small R.
			if entry[1].begins_with("Sansation"): cut.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("ss02"): 1}
			fonts[entry[0]] = cut
	return fonts[kind]

static func text(c: CanvasItem, at: Vector2, value: String, size := 22, color := PAPER, kind := "body", align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	c.draw_string(font(kind), at, value, align, width, size, color)

## Czech typesetting: one-letter words and numbers stay with the word that follows.
static func tie(value: String) -> String:
	if loose == null: loose = RegEx.create_from_string("(?<![\\p{L}\\d])(\\p{L}|\\d+) (?=[\\p{L}\\d])")
	return loose.sub(value, "$1\u00a0", true)

## Wrapped text; returns the height it took.
static func block(c: CanvasItem, at: Vector2, value: String, width: float, size := 22, color := PAPER, kind := "body") -> float:
	value = tie(value)
	c.draw_multiline_string(font(kind), at, value, HORIZONTAL_ALIGNMENT_LEFT, width, size, -1, color)
	return font(kind).get_multiline_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, width, size).y

static func wide(value: String, size: int, kind := "body") -> float:
	return font(kind).get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

## Centred text for use over the 3D scene; the soft edge keeps it legible anywhere.
static func floating(c: CanvasItem, at: Vector2, value: String, size: int, color: Color, kind := "head") -> void:
	var p := at - Vector2(wide(value, size, kind) * 0.5, 0)
	for i in 3:
		c.draw_string_outline(font(kind), p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4 + i * 4, Color(INK, color.a * 0.22))
	c.draw_string(font(kind), p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

static func fill(c: CanvasItem, rect: Rect2, color: Color, radius := 14.0, border := 0.0, edge := INK) -> void:
	box.bg_color = color
	box.set_corner_radius_all(int(radius))
	box.set_border_width_all(int(border))
	box.border_color = edge
	box.anti_aliasing_size = 0.8
	c.draw_style_box(box, rect)

## Enamel sign: flat colour with a thin line just inside the edge.
static func plate(c: CanvasItem, rect: Rect2, color: Color, line: Color, radius := 12.0) -> void:
	fill(c, Rect2(rect.position + Vector2(0, 3), rect.size), Color(0.05, 0.03, 0.01, 0.35 * color.a), radius)
	fill(c, rect, color, radius)
	box.bg_color = Color(0, 0, 0, 0)
	box.set_corner_radius_all(int(radius - 5))
	box.set_border_width_all(2)
	box.border_color = line
	c.draw_style_box(box, rect.grow(-6))

## Small enamel badge with a beetle, readable on dark plates.
static func badge(c: CanvasItem, kind: String, at: Vector2, r: float, side := 0, fade := 1.0) -> void:
	c.draw_circle(at, r, Color(SIDES[side], fade), true, -1.0, true)
	c.draw_arc(at, r - 3.5, 0, TAU, 48, Color(INK, 0.45 * fade), 1.5, true)
	var face := Portraits.of(kind, side)
	if face != null: c.draw_texture_rect(face, Rect2(at - Vector2.ONE * r * 1.3, Vector2.ONE * r * 2.6), false, Color(1, 1, 1, fade))

static func rule(c: CanvasItem, from: Vector2, length: float, color := LINE, thick := 2.0) -> void:
	c.draw_rect(Rect2(from, Vector2(length, thick)), color)

## Health and progress: a row of short bars.
static func pips(c: CanvasItem, at: Vector2, value: int, total: int, on: Color, off: Color, w := 16.0, h := 5.0, gap := 4.0) -> void:
	for i in total:
		fill(c, Rect2(at + Vector2(i * (w + gap), 0), Vector2(w, h)), on if i < value else off, h * 0.5)

## A soft dark pool behind text that sits directly on the scene.
static func shade(c: CanvasItem, center: Vector2, reach: Vector2, strength := 0.7) -> void:
	if haze == null:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		ramp.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.72), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0)])
		haze = GradientTexture2D.new()
		haze.gradient = ramp
		haze.fill = GradientTexture2D.FILL_RADIAL
		haze.fill_from = Vector2(0.5, 0.5)
		haze.fill_to = Vector2(1.0, 0.5)
		haze.width = 256
		haze.height = 256
	c.draw_texture_rect(haze, Rect2(center - reach, reach * 2.0), false, Color(0.05, 0.045, 0.03, strength))

# --- icons: one stroke width, round ends, no decoration ----------------------

static func stroke(c: CanvasItem, at: Vector2, r: float, points: Array, color: Color) -> void:
	var w := maxf(r * 0.17, 1.6)
	var line := PackedVector2Array()
	for p in points: line.append(at + p * r)
	c.draw_polyline(line, color, w, true)
	c.draw_circle(line[0], w * 0.5, color, true, -1.0, true)
	c.draw_circle(line[-1], w * 0.5, color, true, -1.0, true)

static func curve(c: CanvasItem, at: Vector2, r: float, middle: Vector2, radius: float, from: float, to: float, color: Color) -> void:
	var points := []
	for i in 25: points.append(middle + Vector2.from_angle(lerpf(from, to, i / 24.0)) * radius)
	stroke(c, at, r, points, color)

static func head(c: CanvasItem, at: Vector2, r: float, tip: Vector2, angle: float, color: Color, reach := 0.36) -> void:
	stroke(c, at, r, [tip + Vector2.from_angle(angle + 2.42) * reach, tip, tip + Vector2.from_angle(angle - 2.42) * reach], color)

## A bent arrow. The head follows the chord of the last stretch of the bend it covers;
## along the tangent at the very end it looks twisted off the line.
static func bend(c: CanvasItem, at: Vector2, r: float, middle: Vector2, radius: float, from: float, to: float, color: Color, reach := 0.36) -> void:
	curve(c, at, r, middle, radius, from, to, color)
	var way := signf(to - from)
	head(c, at, r, middle + Vector2.from_angle(to) * radius, to + way * (PI * 0.5 - reach / radius * 0.5), color, reach)

static func dot(c: CanvasItem, at: Vector2, r: float, middle: Vector2, radius: float, color: Color) -> void:
	c.draw_circle(at + middle * r, radius * r, color, true, -1.0, true)

static func icon(c: CanvasItem, kind: String, at: Vector2, r: float, color: Color) -> void:
	# Strokes overlap at the joints, so a faint icon is mixed, never see-through.
	if color.a < 1.0:
		var under := INK if color.get_luminance() > 0.4 else PAPER
		color = Color(under.lerp(Color(color, 1.0), color.a), 1.0)
	match kind:
		"horn", "slam":
			dot(c, at, r, Vector2(-0.66, 0), 0.24, color)
			stroke(c, at, r, [Vector2(-0.18, 0), Vector2(0.82, 0)], color)
			head(c, at, r, Vector2(0.86, 0), 0, color)
		"flip":
			bend(c, at, r, Vector2(0, 0.3), 0.72, 0.0, -PI * 0.97, color)
			dot(c, at, r, Vector2(0.72, 0.52), 0.22, color)
		"bulldoze":
			for x in [-0.68, -0.12, 0.44]: stroke(c, at, r, [Vector2(x, -0.52), Vector2(x + 0.42, 0), Vector2(x, 0.52)], color)
		"grab":
			curve(c, at, r, Vector2.ZERO, 0.82, PI * 0.68, PI * 1.32, color)
			curve(c, at, r, Vector2.ZERO, 0.82, -PI * 0.32, PI * 0.32, color)
			dot(c, at, r, Vector2.ZERO, 0.24, color)
		"crush", "bite":
			stroke(c, at, r, [Vector2(-0.86, -0.5), Vector2(-0.38, 0), Vector2(-0.86, 0.5)], color)
			stroke(c, at, r, [Vector2(0.86, -0.5), Vector2(0.38, 0), Vector2(0.86, 0.5)], color)
			dot(c, at, r, Vector2.ZERO, 0.17, color)
		"whirl", "roll":
			bend(c, at, r, Vector2.ZERO, 0.72, -PI * 0.42, PI * 1.12, color)
			if kind == "roll": dot(c, at, r, Vector2.ZERO, 0.2, color)
		"spray":
			dot(c, at, r, Vector2(-0.7, 0), 0.2, color)
			stroke(c, at, r, [Vector2(-0.28, 0), Vector2(0.86, 0)], color)
			stroke(c, at, r, [Vector2(-0.3, -0.2), Vector2(0.7, -0.66)], color)
			stroke(c, at, r, [Vector2(-0.3, 0.2), Vector2(0.7, 0.66)], color)
		"lob":
			bend(c, at, r, Vector2(-0.12, 0.4), 0.72, -PI * 0.98, -PI * 0.14, color)
			stroke(c, at, r, [Vector2(0.18, 0.66), Vector2(0.92, 0.66)], color)
		"bigbang", "blast":
			for i in 8: stroke(c, at, r, [Vector2.from_angle(i * PI / 4) * 0.46, Vector2.from_angle(i * PI / 4) * (0.92 if i % 2 == 0 else 0.76)], color)
			dot(c, at, r, Vector2.ZERO, 0.2, color)
		"dash":
			stroke(c, at, r, [Vector2(-0.3, 0), Vector2(0.84, 0)], color)
			head(c, at, r, Vector2(0.88, 0), 0, color, 0.44)
			for y in [-0.42, 0.42]: stroke(c, at, r, [Vector2(-0.86, y), Vector2(-0.1, y)], color)
		"swap":
			stroke(c, at, r, [Vector2(-0.8, -0.32), Vector2(0.8, -0.32)], color)
			head(c, at, r, Vector2(0.82, -0.32), 0, color, 0.34)
			stroke(c, at, r, [Vector2(-0.8, 0.32), Vector2(0.8, 0.32)], color)
			head(c, at, r, Vector2(-0.82, 0.32), PI, color, 0.34)
		"blur":
			for radius in [0.42, 0.86, 1.3]: curve(c, at, r, Vector2(-0.62, 0), radius, -0.8, 0.8, color)
		"roll_ball":
			curve(c, at, r, Vector2(-0.42, 0), 0.44, 0, TAU, color)
			stroke(c, at, r, [Vector2(0.24, 0), Vector2(0.84, 0)], color)
			head(c, at, r, Vector2(0.88, 0), 0, color)
		"heap":
			curve(c, at, r, Vector2(0, -0.12), 0.56, 0, TAU, color)
			stroke(c, at, r, [Vector2(-0.84, 0.72), Vector2(0.84, 0.72)], color)
		"avalanche":
			for a in [-0.62, 0.0, 0.62]:
				var tip := Vector2(-0.8, 0) + Vector2.from_angle(a) * 1.35
				stroke(c, at, r, [Vector2(-0.8, 0) + Vector2.from_angle(a) * 0.3, Vector2(-0.8, 0) + Vector2.from_angle(a) * 1.05], color)
				dot(c, at, r, tip, 0.2, color)
		"harpoon":
			stroke(c, at, r, [Vector2(0.44, 0), Vector2(-0.8, 0)], color)
			head(c, at, r, Vector2(-0.84, 0), PI, color)
			curve(c, at, r, Vector2(0.44, 0), 0.4, -PI * 0.5, PI * 0.5, color)
		"surge":
			for y in [-0.42, 0.06, 0.54]:
				var line := []
				for i in 17: line.append(Vector2(-0.84 + i * 0.105, y + sin(i * PI / 4.0) * 0.15))
				stroke(c, at, r, line, color)
		"vortex":
			var spiral := []
			for i in 41: spiral.append(Vector2.from_angle(i * TAU * 1.7 / 40.0) * (0.12 + i * 0.019))
			stroke(c, at, r, spiral, color)
		"balm":
			stroke(c, at, r, [Vector2(0, -0.76), Vector2(0, 0.76)], color)
			stroke(c, at, r, [Vector2(-0.76, 0), Vector2(0.76, 0)], color)
		"goo":
			var drop := [Vector2(0, -0.86)]
			for i in 17: drop.append(Vector2(0, 0.24) + Vector2.from_angle(-0.5 + i * (PI + 1.0) / 16.0) * 0.54)
			drop.append(Vector2(0, -0.86))
			stroke(c, at, r, drop, color)
		"swarm":
			for p in [Vector2(0, -0.5), Vector2(-0.56, 0.42), Vector2(0.56, 0.42)]:
				stroke(c, at, r, [p + Vector2(0, -0.3), p + Vector2(0, 0.3)], color)
				stroke(c, at, r, [p + Vector2(-0.3, 0), p + Vector2(0.3, 0)], color)
		"leap":
			bend(c, at, r, Vector2(0, 0.3), 0.7, -PI, -PI * 0.03, color)
			stroke(c, at, r, [Vector2(-0.9, 0.72), Vector2(-0.4, 0.72)], color)
			stroke(c, at, r, [Vector2(0.4, 0.72), Vector2(0.98, 0.72)], color)
		"snap":
			stroke(c, at, r, [Vector2(-0.84, 0.66), Vector2(0.2, 0.66)], color)
			stroke(c, at, r, [Vector2(-0.7, 0.4), Vector2(0.6, -0.56)], color)
			head(c, at, r, Vector2(0.66, -0.6), -0.64, color)
		"quake":
			stroke(c, at, r, [Vector2(0, -0.86), Vector2(0, 0.14)], color)
			head(c, at, r, Vector2(0, 0.2), PI * 0.5, color)
			stroke(c, at, r, [Vector2(-0.9, 0.36), Vector2(-0.6, 0.66), Vector2(-0.3, 0.46), Vector2(0, 0.76), Vector2(0.3, 0.46), Vector2(0.6, 0.66), Vector2(0.9, 0.36)], color)
		"scythe":
			curve(c, at, r, Vector2(0, 0.42), 0.88, -PI * 0.92, -PI * 0.08, color)
			dot(c, at, r, Vector2(0, 0.42), 0.18, color)
		"brace":
			stroke(c, at, r, [Vector2(0, -0.84), Vector2(0.66, -0.56), Vector2(0.62, 0.1), Vector2(0.36, 0.56), Vector2(0, 0.84), Vector2(-0.36, 0.56), Vector2(-0.62, 0.1), Vector2(-0.66, -0.56), Vector2(0, -0.84)], color)
		"sting":
			stroke(c, at, r, [Vector2(0, -0.8), Vector2(0, 0.76)], color)
			head(c, at, r, Vector2(0, 0.8), PI / 2, color)
		"shot":
			curve(c, at, r, Vector2.ZERO, 0.56, 0, TAU, color)
			for i in 4: stroke(c, at, r, [Vector2.from_angle(i * PI / 2) * 0.56, Vector2.from_angle(i * PI / 2) * 0.92], color)
		"undo":
			bend(c, at, r, Vector2(0.06, 0.1), 0.62, PI * 0.62, -PI * 0.86, color, 0.42)
		"cocoon":
			var shape := PackedVector2Array()
			for i in 32:
				var a := i * TAU / 32
				shape.append(at + Vector2(cos(a) * r * (0.52 + 0.07 * sin(a)), sin(a) * r * 0.84))
			c.draw_colored_polygon(shape, color)
			shape.append(shape[0])
			c.draw_polyline(shape, color, 1.0, true)
		"star":
			var star := PackedVector2Array()
			for i in 10: star.append(at + Vector2.from_angle(-PI * 0.5 + i * PI / 5) * r * (1.0 if i % 2 == 0 else 0.46))
			c.draw_colored_polygon(star, color)
			star.append(star[0])
			c.draw_polyline(star, color, 1.5, true)
		"battle":
			stroke(c, at, r, [Vector2(-0.6, -0.6), Vector2(0.6, 0.6)], color)
			stroke(c, at, r, [Vector2(0.6, -0.6), Vector2(-0.6, 0.6)], color)
		"elite":
			stroke(c, at, r, [Vector2(-0.66, -0.12), Vector2(0, -0.72), Vector2(0.66, -0.12)], color)
			stroke(c, at, r, [Vector2(-0.66, 0.52), Vector2(0, -0.08), Vector2(0.66, 0.52)], color)
		"workshop":
			var nut := []
			for i in 7: nut.append(Vector2.from_angle(i * PI / 3) * 0.86)
			stroke(c, at, r, nut, color)
			curve(c, at, r, Vector2.ZERO, 0.32, 0, TAU, color)
		"boss":
			stroke(c, at, r, [Vector2(-0.78, 0.56), Vector2(-0.84, -0.46), Vector2(-0.36, 0.02), Vector2(0, -0.66), Vector2(0.36, 0.02), Vector2(0.84, -0.46), Vector2(0.78, 0.56), Vector2(-0.78, 0.56)], color)
		"roh":
			curve(c, at, r, Vector2(-0.3, -0.36), 0.98, -0.06, PI * 0.52, color)
			curve(c, at, r, Vector2(-0.3, -0.36), 0.52, -0.06, PI * 0.52, color)
		"krovky":
			var shell := []
			for i in 33: shell.append(Vector2(cos(i * TAU / 32) * 0.62, sin(i * TAU / 32) * 0.86))
			stroke(c, at, r, shell, color)
			stroke(c, at, r, [Vector2(0, -0.86), Vector2(0, 0.86)], color)
		"bio":
			for i in 3: stroke(c, at, r, [Vector2.from_angle(i * PI / 3 + PI / 6) * 0.82, -Vector2.from_angle(i * PI / 3 + PI / 6) * 0.82], color)
