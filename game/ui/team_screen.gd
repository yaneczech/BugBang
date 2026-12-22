class_name TeamScreen
extends Tray

signal back
signal chosen(kinds: Array)
var picked: Array = ["rhino", "stag", "bombardier"]
var go := Chip.new("Vyrazit", Vector2.ZERO, Vector2(260, 72), "solid", true)
var away := Chip.new("Zpět", Vector2.ZERO, Vector2(80, 72), "link", true)
var who := -1          # -1 campaign, 0 or 1 for a player of a duel
var mine := false      # online: this is my team
var waiting := false
var levels: Array = []   # what can be chosen: Defs.LEVELS or Defs.RIVALS
var level := 1
var open_levels := 99    # how many of them are unlocked
var level_spots: Array[Rect2] = []
var level_hover := -1
var cards := {}
var hover := ""
var shown := "rhino"   # whose page is open on the right

func _ready() -> void:
	go.pressed.connect(func(): chosen.emit(picked.duplicate()))
	add_child(go)
	away.pressed.connect(func(): back.emit())
	add_child(away)

func _process(delta: float) -> void:
	super(delta)
	go.position = Vector2(size.x - Ui.EDGE - 260, 88)
	go.disabled = picked.size() != 3 or waiting
	go.caption = "Čekám na soupeře" if waiting else ("Další hráč" if who == 0 and not mine else "Do boje" if who >= 0 else "Vyrazit")
	away.position = Vector2(size.x - Ui.EDGE - 380, 88)
	hover = ""
	for kind in cards:
		if cards[kind].has_point(get_local_mouse_position()): hover = kind
	if hover != "": shown = hover
	level_hover = level_at(get_local_mouse_position())
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if hover != "" or (level_hover >= 0 and level_hover < open_levels) else CURSOR_ARROW

func level_at(at: Vector2) -> int:
	for index in level_spots.size():
		if level_spots[index].has_point(at): return index
	return -1

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		hover = ""
		for kind in cards:
			if cards[kind].has_point(event.position): hover = kind
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and level_at(event.position) >= 0:
		var wish := level_at(event.position)
		if wish < open_levels: level = wish
		Sfx.play("select" if wish < open_levels else "deny")
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and hover != "" and not waiting:
		if hover in picked: picked.erase(hover)
		else:
			# A full team makes room by itself: whoever was chosen first steps out.
			if picked.size() == 3: picked.pop_front()
			picked.append(hover)
		Sfx.play("select")

func _draw() -> void:
	tray()
	page(Rect2(72, 220, size.x - 144, size.y - 256))
	draw_levels()
	heading("Sestava" if who < 0 else ("Tvoje trojice" if mine else "Hráč %d" % (who + 1)), ("" if who < 0 else "Hraješ za %s. " % ["žluté", "modré"][who]) + "Vyber tři brouky. Máš %d ze 3." % picked.size() + ("" if who < 0 or not levels.is_empty() else "   Vyhrává, kdo vyřadí celou trojici, nebo obě kukly."))
	var side := 500.0
	var left := Ui.EDGE - 16.0
	var wide := (size.x - Ui.EDGE - side - 56.0 - left) / 4.0
	var tall := (size.y - 256.0 - 28.0) / 2.0
	var index := 0
	for kind in Defs.HEROES:
		var on: bool = kind in picked
		var rect := Rect2(left + (index % 4) * wide, 234 + (index / 4) * tall, wide, tall)
		cards[kind] = rect
		var data: Dictionary = Defs.HEROES[kind]
		if kind == shown: Ui.fill(self, rect.grow(-6), Color(Ui.INK, 0.06), 12)
		var radius := minf(108.0, (tall - 120.0) * 0.42)
		var middle := Vector2(rect.get_center().x, rect.position.y + radius + maxf(24.0, (tall - radius * 2.0 - 112.0) * 0.5))
		specimen(kind, middle, radius + (5.0 if kind == hover else 0.0), on, Color.WHITE, maxi(who, 0))
		Ui.text(self, Vector2(rect.position.x, middle.y + radius + 58), data.name, 38, Ui.INK, "name", HORIZONTAL_ALIGNMENT_CENTER, wide)
		Ui.text(self, Vector2(rect.position.x, middle.y + radius + 90), data.role, 21, Ui.QUIET, "body", HORIZONTAL_ALIGNMENT_CENTER, wide)
		index += 1
	draw_page(Vector2(size.x - Ui.EDGE - side, 262), side)

## How hard it should be: one enamel plate, the chosen part is yellow.
func draw_levels() -> void:
	if levels.is_empty(): return
	var wide := 172.0
	var right := size.x - Ui.EDGE - 430.0
	var rect := Rect2(right - wide * levels.size(), 88, wide * levels.size(), 72)
	level_spots.clear()
	Ui.plate(self, rect, Ui.INK, Color(Ui.PAPER, 0.28))
	for index in levels.size():
		var part := Rect2(rect.position + Vector2(index * wide, 0), Vector2(wide, 72))
		level_spots.append(part)
		var open := index < open_levels
		if index == level: Ui.fill(self, part.grow(-10), Ui.GOLD, 6)
		elif index == level_hover and open: Ui.fill(self, part.grow(-10), Color(Ui.PAPER, 0.14), 6)
		Ui.text(self, part.position + Vector2(0, 46), levels[index].name, 28, Ui.INK if index == level else Color(Ui.PAPER, 1.0 if open else 0.36), "head", HORIZONTAL_ALIGNMENT_CENTER, wide)
	var about := level_hover if level_hover >= 0 else level
	var line: String = levels[about].text if about < open_levels else "Otevře se, až vyhraješ výpravu na úrovni %s." % levels[about - 1].name
	Ui.text(self, Vector2(rect.position.x, 194), line, 22, Ui.INK, "body", HORIZONTAL_ALIGNMENT_LEFT, size.x - rect.position.x - Ui.EDGE)

## Everything about one beetle; follows the mouse.
func draw_page(at: Vector2, w: float) -> void:
	var data: Dictionary = Defs.HEROES[shown]
	draw_line(at + Vector2(-30, 0), Vector2(at.x - 30, size.y - 76), Ui.LINE, 2.0)
	Ui.text(self, at + Vector2(0, 46), data.name, 64, Ui.INK, "name")
	Ui.text(self, at + Vector2(0, 82), data.latin, 26, Ui.QUIET, "latin")
	Ui.pips(self, at + Vector2(0, 106), data.hp, data.hp, Ui.INK, Ui.LINE, 26, 7)
	Ui.text(self, at + Vector2(data.hp * 30.0 + 12, 118), "%d %s" % [data.hp, "životy" if data.hp < 5 else "životů"], 20, Ui.QUIET)
	Ui.block(self, at + Vector2(0, 166), data.blurb, w, 23, Ui.INK)
	var y := at.y + 252.0
	for id in data.skills + [data.ult]:
		var skill: Dictionary = Defs.SKILLS[id]
		Ui.rule(self, Vector2(at.x, y), w)
		Ui.icon(self, id, Vector2(at.x + 26, y + 48), 21, Ui.INK)
		Ui.text(self, Vector2(at.x + 70, y + 42), skill.name, 25, Ui.INK, "bold")
		Ui.text(self, Vector2(at.x, y + 42), "Třesk" if skill.get("ult", false) else "%d AB" % skill.cost, 20, Ui.QUIET, "body", HORIZONTAL_ALIGNMENT_RIGHT, w)
		Ui.block(self, Vector2(at.x + 70, y + 72), skill.text, w - 74, 20, Ui.QUIET)
		y += 138.0
