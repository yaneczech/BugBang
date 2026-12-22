class_name MapScreen
extends Tray

signal back
signal travel(id: int)
var run: Run
var spots := {}
var hover := -1
var away := Chip.new("Menu", Vector2.ZERO, Vector2(80, 60), "link")
const NAMES := {"battle": "Nájezd", "elite": "Rudá garda", "workshop": "Dílna", "boss": "Kudlanka"}
const NOTES := {
	"battle": "Ubraň kukly pět tahů. Odměna je smalt a jeden díl.",
	"elite": "Silnější nepřátelé, ale o 20 smaltu víc.",
	"workshop": "Oprav brouky a nakup díly.",
	"boss": "Královna kudlanek. Tady výprava končí.",
}

func _ready() -> void:
	away.pressed.connect(func(): back.emit())
	add_child(away)

func _process(delta: float) -> void:
	super(delta)
	away.position = Vector2(size.x - Ui.EDGE - Ui.wide("Menu", 30, "bold"), size.y - 158)
	hover = find(get_local_mouse_position())
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if hover in run.options() else CURSOR_ARROW

func find(at: Vector2) -> int:
	for id in spots:
		if spots[id].distance_to(at) < 58: return id
	return -1

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse: hover = find(event.position)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and hover in run.options():
		Sfx.play("turn")
		travel.emit(hover)

func _draw() -> void:
	tray()
	var open := run.options()
	# The subtitle doubles as the description of whatever the mouse is on.
	var line := "Vyber další zastávku."
	if hover >= 0:
		var node: Dictionary = run.nodes[hover]
		line = "%s. %s" % [NAMES[node.type], NOTES[node.type]]
		if node.type != "workshop":
			for entry in Defs.BIOMES:
				if entry.id == node.biome: line = "%s, %s. %s" % [NAMES[node.type], entry.name.to_lower(), NOTES[node.type]]
	heading("Výprava", "%s výprava. %s" % [Defs.LEVELS[run.hard].name, line] if hover < 0 else line)
	purse(run.enamel)
	for node in run.nodes:
		var x := lerpf(Ui.EDGE + 40, size.x - Ui.EDGE - 56, node.col / 5.0)
		spots[node.id] = Vector2(x, size.y * 0.5 + (node.row - (node.rows - 1) * 0.5) * 176.0)
	for node in run.nodes:
		for link in node.links:
			var a: Vector2 = spots[node.id]
			var b: Vector2 = spots[link]
			var live: bool = node.id == run.current
			var d := (b - a).normalized()
			draw_line(a + d * 56, b - d * 56, Ui.INK if live else Color(Ui.INK, 0.3), 5.0 if live else 3.0, true)
	for node in run.nodes:
		var at: Vector2 = spots[node.id]
		var can: bool = node.id in open
		var here: bool = node.id == run.current
		var gone: bool = run.current >= 0 and node.col <= run.nodes[run.current].col and not here
		var r := 40.0 if node.type != "boss" else 52.0
		if can:
			r += 3.0 + sin(time * 3.0) * 2.0 + (5.0 if hover == node.id else 0.0)
			draw_circle(at, r, Ui.GOLD, true, -1.0, true)
			draw_arc(at, r - 6, 0, TAU, 64, Color(Ui.INK, 0.5), 2.0, true)
		elif here: draw_circle(at, r, Ui.INK, true, -1.0, true)
		else:
			draw_circle(at, r, Ui.PAPER if not gone else Color(Ui.PAPER, 0.5), true, -1.0, true)
			draw_arc(at, r - 6, 0, TAU, 64, Color(Ui.INK, 0.16), 2.0, true)
		Ui.icon(self, node.type, at, r * 0.42, Ui.PAPER if here else (Color(Ui.INK, 0.28) if gone else Ui.INK))
		if not gone:
			Ui.text(self, at + Vector2(-110, r + 32), NAMES[node.type], 24, Color(Ui.INK, 1.0 if can or here or hover == node.id else 0.66), "head", HORIZONTAL_ALIGNMENT_CENTER, 220)
	draw_roster()

func draw_roster() -> void:
	var y := size.y - 196.0
	Ui.plate(self, Rect2(72, y, size.x - 144, 136), Ui.INK, Color(Ui.PAPER, 0.25), 14)
	var x := Ui.EDGE
	for hero in run.heroes:
		Ui.badge(self, hero.kind, Vector2(x + 48, y + 67), 44)
		Ui.text(self, Vector2(x + 122, y + 58), Defs.HEROES[hero.kind].name, 32, Ui.PAPER, "head")
		Ui.pips(self, Vector2(x + 122, y + 74), hero.hp, hero.max, Ui.GOLD, Color(Ui.PAPER, 0.2), 16, 6)
		var names := []
		for slot in hero.parts: names.append(Defs.PARTS[hero.parts[slot]].name)
		Ui.text(self, Vector2(x + 122, y + 112), ", ".join(names) if not names.is_empty() else "bez dílů", Chip.fit(", ".join(names), 18, 330), Ui.MUTED, "body", HORIZONTAL_ALIGNMENT_LEFT, 330)
		x += 480
