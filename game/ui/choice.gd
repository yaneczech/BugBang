class_name Choice
extends Control
## A row of words of which one is chosen.

signal picked(index: int)
var options: Array = []
var chosen := 0
var locked := -1          # an option that only shows a state and cannot be picked
var over := -1

func _init(words: Array, index: int, at: Vector2, dimensions: Vector2) -> void:
	options = words
	chosen = index
	position = at
	size = dimensions
	mouse_filter = MOUSE_FILTER_STOP
	mouse_exited.connect(func(): over = -1; queue_redraw())

func cell(index: int) -> Rect2:
	var w := size.x / options.size()
	return Rect2(index * w, 0, w, size.y)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		var index := clampi(int(event.position.x / size.x * options.size()), 0, options.size() - 1)
		if index != over:
			over = index
			mouse_default_cursor_shape = CURSOR_ARROW if index == locked else CURSOR_POINTING_HAND
			if index != chosen and index != locked: Sfx.play("hover", 0.0, -10.0)
			queue_redraw()
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if index == chosen or index == locked: return
			chosen = index
			Sfx.play("click", 0.05, -4.0)
			queue_redraw()
			picked.emit(index)

func _draw() -> void:
	Ui.fill(self, Rect2(Vector2.ZERO, size), Color(Ui.PAPER, 0.09), 9)
	for i in options.size():
		var rect := cell(i)
		if i == chosen: Ui.fill(self, rect.grow(-3), Ui.GOLD, 7)
		var ink := Ui.INK if i == chosen else Color(Ui.MUTED, 0.4) if i == locked else Ui.PAPER if i == over else Ui.MUTED
		Ui.text(self, rect.position + Vector2(0, size.y * 0.5 + 7.5), options[i], Chip.fit(options[i], 21, rect.size.x - 14), ink, "bold", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
