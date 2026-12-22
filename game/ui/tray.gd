class_name Tray
extends Control
## The enamel workshop tray; atlas pages and sign plates are laid on it.

var time := 0.0

func _process(delta: float) -> void:
	time += delta
	queue_redraw()

func tray() -> void:
	var picture := BoardTerrain.load_texture("tray")
	# The rim keeps its distance from the text in a window of any shape.
	var area := Vector2(size.x, size.x * picture.get_height() / picture.get_width() * size.y / (size.x * 0.5625)) * 1.05
	draw_texture_rect(picture, Rect2((size - area) * 0.5, area), false)

func page(rect: Rect2, color := Ui.PAPER) -> void:
	for i in 4: Ui.fill(self, Rect2(rect.position + Vector2(0, 6), rect.size).grow(i * 5.0), Color(0.12, 0.07, 0.02, 0.09), 10 + i * 5)
	Ui.fill(self, rect, color, 8)

func heading(title: String, sub := "") -> void:
	Ui.text(self, Vector2(Ui.EDGE - 4, 146), title, 96, Ui.INK, "title")
	if sub != "": Ui.text(self, Vector2(Ui.EDGE, 194), sub, 24, Ui.INK)

func purse(amount: int) -> void:
	Ui.text(self, Vector2(size.x - Ui.EDGE - 400, 146), str(amount), 96, Ui.INK, "title", HORIZONTAL_ALIGNMENT_RIGHT, 400)
	Ui.text(self, Vector2(size.x - Ui.EDGE - 400, 194), "smaltu", 24, Ui.INK, "body", HORIZONTAL_ALIGNMENT_RIGHT, 400)

## A beetle on an enamel badge; yellow means chosen.
func specimen(kind: String, middle: Vector2, radius: float, on: bool, tint := Color.WHITE, player := 0) -> void:
	draw_circle(middle, radius, Ui.SIDES[player] if on else Ui.SHELL, true, -1.0, true)
	draw_arc(middle, radius - 8, 0, TAU, 96, Color(Ui.INK, 0.5 if on else 0.14), 2.0, true)
	var face := Portraits.of(kind, player)
	var side := radius * 2.5
	if face != null: draw_texture_rect(face, Rect2(middle - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, tint)
