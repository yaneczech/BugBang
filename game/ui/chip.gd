class_name Chip
extends Button
## Every button in the game. `look`: solid (main action), quiet (outline-free
## secondary), link (text only) or tile (icon with a caption underneath).

var look := "solid"
var on_paper := false
var caption := ""
var sub := ""
var icon_name := ""
var key_hint := ""
var cost := -1
var font_size := 30
var active := false
var hot := false            # turns a solid button yellow: this is the thing to do now
var charge := -1.0          # 0..1 draws the special attack filling up
var glow := 0.0

func _init(label := "", at := Vector2.ZERO, dimensions := Vector2(200, 64), new_look := "solid", paper := false) -> void:
	caption = label
	position = at
	size = dimensions
	custom_minimum_size = dimensions
	if new_look == "link": size.x = Ui.wide(label, font_size, "bold") + 8.0
	look = new_look
	on_paper = paper
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(func(): if not disabled: Sfx.play("hover", 0.0, -10.0))
	pressed.connect(func(): Sfx.play("click", 0.05, -4.0))

func _process(delta: float) -> void:
	glow = move_toward(glow, 1.0 if is_hovered() and not disabled else 0.0, delta * 8.0)
	queue_redraw()

func _draw() -> void:
	var fore := Ui.INK if on_paper else Ui.PAPER
	var back := Ui.PAPER if on_paper else Ui.INK
	var rect := Rect2(Vector2(0, 2.0 if button_pressed else 0.0), size)
	if look == "tile":
		draw_tile(rect)
		return
	var ink := fore
	match look:
		"solid":
			var base := Ui.GOLD if hot else fore
			ink = back if not hot and glow < 0.5 else Ui.INK
			Ui.plate(self, rect, Color(base.lerp(Ui.GOLD, glow), 0.3 if disabled else 1.0), Color(ink, 0.4))
		"quiet":
			Ui.plate(self, rect, Color(Ui.INK.lerp(Color("4a4230"), glow), 0.86), Color(Ui.PAPER, 0.12 if disabled else 0.28))
			if disabled: ink = Color(fore, 0.3)
		"link":
			ink = Color(fore, 0.3 if disabled else 1.0)
			if not on_paper: ink = ink.lerp(Ui.GOLD, glow)
			else: Ui.rule(self, Vector2(0, size.y * 0.5 + font_size * 0.62), Ui.wide(caption, font_size, voice()) * glow, Ui.INK, 3)
	if icon_name != "" and caption == "":
		Ui.icon(self, icon_name, rect.get_center(), size.y * 0.24, Color(ink, 0.3 if disabled else 1.0))
		return
	var align := HORIZONTAL_ALIGNMENT_LEFT if look == "link" else HORIZONTAL_ALIGNMENT_CENTER
	Ui.text(self, rect.position + Vector2(0, size.y * (0.5 if sub == "" else 0.36) + font_size * 0.35), caption, font_size, ink, voice(), align, size.x)
	if sub != "":
		Ui.text(self, rect.position + Vector2(0, size.y * 0.5 + font_size * 0.86), sub, 19, Color(ink, 0.7), "body", align, -1.0 if look == "link" else size.x)

func draw_tile(rect: Rect2) -> void:
	var side := rect.size.x
	var plate := Rect2(rect.position, Vector2(side, side))
	var ready := charge >= 1.0
	var ink := Color(Ui.PAPER, 0.34) if disabled else Ui.PAPER
	var base := Color(Ui.INK, 0.62 if disabled else 0.86)
	if active or (ready and not disabled):
		base = Ui.GOLD
		ink = Ui.INK
	elif glow > 0.0: base = Color(Ui.INK.lerp(Color("4a4637"), glow), 0.92)
	Ui.plate(self, plate, base, Color(ink, 0.28), 14)
	Ui.icon(self, icon_name, plate.get_center(), side * 0.25, ink)
	if charge >= 0.0 and charge < 1.0:
		# The special attack fills up along the bottom edge of its own button.
		Ui.pips(self, plate.position + Vector2(16, side - 20), int(round(charge * Defs.BANG_MAX)), Defs.BANG_MAX, Ui.GOLD, Color(Ui.PAPER, 0.2), (side - 32 - 7 * 3) / 8.0, 4, 3)
	elif cost > 0:
		for i in cost: draw_circle(plate.position + Vector2(21 + i * 13, 21), 4.0, Color(ink, ink.a), true, -1.0, true)
	if key_hint != "":
		Ui.text(self, plate.position + Vector2(side - 30, 28), key_hint, 17, Color(ink, ink.a * 0.6), "bold")
	var room := side + 24
	Ui.text(self, plate.position + Vector2(-12, side + 27), sub, fit(sub, 19, room), Color(Ui.PAPER, 0.5 if disabled else 1.0), "bold", HORIZONTAL_ALIGNMENT_CENTER, room)

func voice() -> String: return "bold" if look == "link" else "head"

static func fit(line: String, wish: int, room: float) -> int:
	while wish > 14 and Ui.wide(line, wish, "bold") > room: wish -= 1
	return wish
