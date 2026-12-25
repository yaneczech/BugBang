class_name MenuScreen
extends Node3D

signal start
signal duel
signal online
signal rival
signal resume
signal resume_duel
signal puzzles
signal settings
var saved: Run
var saved_duel := false
var stage := Stage.new()
var terrain := BoardTerrain.new()
var actors: Array[BugActor] = []
var clock := 0.0
var fx := Fx.new()

func _ready() -> void:
	add_child(stage)
	var battle := LevelGen.build("yard", 0, "battle", 4242)
	for cell in battle.cells:
		battle.cells[cell].t = "moss" if (cell.x * 7 + cell.y * 13) % 5 == 0 else "dirt"
		battle.cells[cell].h = 1 if Hex.to_world(cell).length() < 4.5 else battle.cells[cell].h
	add_child(terrain)
	terrain.build(battle, "yard", 12)
	terrain.fade_overlay(0.0)
	add_child(fx)
	for setup in [["rhino", Vector2(1.2, 0.3), 0.12], ["stag", Vector2(3.5, 0.1), PI + 0.1], ["scout", Vector2(2.7, -2.1), -0.4], ["ant", Vector2(4.8, -2.0), PI - 0.4], ["bombardier", Vector2(1.3, 2.2), -0.25]]:
		var bug := BugActor.new()
		bug.ground = terrain.stand_height
		add_child(bug)
		bug.setup(setup[0])
		var at: Vector2 = setup[1]
		bug.position = Vector3(at.x, terrain.stand_height(at.x, at.y), at.y)
		bug.yaw = setup[2]
		bug.yaw_target = setup[2]
		bug.plant_all()
		actors.append(bug)
	var cap := Props.new()
	add_child(cap)
	cap.setup("cap")
	cap.position = Vector3(3.6, terrain.height_at(3.6, 2.0), 2.0)
	stage.drift = 5.0
	stage.look_from(Vector3(1.0, 0.85, 0.1), 8.2, 17.0, 6.0, true)
	var layer := CanvasLayer.new()
	add_child(layer)
	var face := MenuFace.new()
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face.menu = self
	layer.add_child(face)

func _process(delta: float) -> void:
	clock += delta
	if clock > 3.4:
		clock = 0.0
		var one := actors[randi() % 2]
		var other := actors[1] if one == actors[0] else actors[0]
		one.strike("ram" if one.kind == "rhino" else "jaws")
		await get_tree().create_timer(0.24).timeout
		if not is_inside_tree(): return
		other.recoil(Vector3(1 if one.kind == "rhino" else -1, 0, 0))
		fx.hit((one.position + other.position) * 0.5 + Vector3(0, 0.6, 0), 2)
		fx.dust(other.position, 8)

## Two sides of one enamel plate, words on yours, the rival on the other. Hovering brings him closer.
class VersusChip extends Chip:
	const CUT := 0.68      # where the second side starts
	const LEAN := 34.0
	func side_shape(rect: Rect2) -> PackedVector2Array:
		var r := 14.0
		var x := rect.position.x + rect.size.x * CUT
		var line := PackedVector2Array([Vector2(x, rect.end.y), Vector2(x + LEAN, rect.position.y)])
		for i in 9: line.append(Vector2(rect.end.x - r, rect.position.y + r) + Vector2.from_angle(-PI * 0.5 + i * PI / 16) * r)
		for i in 9: line.append(Vector2(rect.end.x - r, rect.end.y - r) + Vector2.from_angle(i * PI / 16) * r)
		return line
	func _draw() -> void:
		var rect := Rect2(Vector2(0, 3.0 if button_pressed else 0.0), size)
		var warm: Color = Ui.GOLD.lerp(Color.WHITE, glow * 0.16)
		var cool: Color = Ui.SKY.lerp(Color.WHITE, glow * 0.16)
		if not button_pressed: Ui.fill(self, Rect2(rect.position + Vector2(0, 6), rect.size), Color(0.05, 0.03, 0.01, 0.55), 14)
		Ui.fill(self, rect, warm, 14)
		var shape := side_shape(rect)
		draw_colored_polygon(shape, cool)
		var outline := shape.duplicate()
		outline.append(shape[0])
		draw_polyline(outline, cool, 1.0, true)
		draw_line(shape[0], shape[1], Ui.INK, 5.0, true)
		# Yellow belongs to the words alone; the rival waits on the other side.
		var face := Portraits.of("bombardier", 1)
		if face != null:
			var middle := rect.position + Vector2(rect.size.x * 0.858 - glow * 6.0, rect.size.y * 0.42)
			draw_texture_rect(face, Rect2(middle - Vector2.ONE * 69, Vector2.ONE * 138), false)
		Ui.text(self, rect.position + Vector2(26, 62), caption, 54, Ui.INK, "head")
		Ui.text(self, rect.position + Vector2(27, 94), sub, 23, Ui.INK, "body")

class MenuFace extends Control:
	var menu: MenuScreen
	var lift := 0.0          # a longer list pushes everything up
	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		var y := [44.0]          # from the middle of the window down
		# Unfinished games add their own lines; the list then sits a little tighter.
		var more := int(menu.saved != null) + int(menu.saved_duel)
		var pitch: float = [51.0, 47.0, 45.0][more]
		lift = [0.0, 28.0, 46.0][more]
		var add := func(label: String, sub: String, primary: bool, action: Callable):
			# The main button is exactly as wide as BANG above it.
			var chip: Chip = VersusChip.new(label, Vector2(Ui.EDGE, y[0]), Vector2(roundf(Ui.wide("BANG", 260, "title")) - 18.0, 116)) if primary else Chip.new(label, Vector2(Ui.EDGE, y[0]), Vector2(300, 45), "link")
			chip.sub = sub
			if primary:
				y[0] += 146.0
			else: y[0] += pitch
			chip.pressed.connect(action)
			chip.set_meta("drop", chip.position.y)
			add_child(chip)
		add.call("Zápas pro dva", "u jednoho počítače", true, func(): menu.duel.emit())
		if menu.saved_duel: add.call("Dohrát zápas", "", false, func(): menu.resume_duel.emit())
		add.call("Proti počítači", "", false, func(): menu.rival.emit())
		add.call("Online zápas", "", false, func(): menu.online.emit())
		if menu.saved != null:
			add.call("Pokračovat ve výpravě", "", false, func(): menu.resume.emit())
		add.call("Nová výprava", "", false, func(): menu.start.emit())
		add.call("Hlavolamy", "", false, func(): menu.puzzles.emit())
		add.call("Nastavení a nápověda", "", false, func(): menu.settings.emit())
		add.call("Ukončit", "", false, func(): get_tree().quit())
		arrange()
		resized.connect(arrange)
	func arrange() -> void:
		for chip in get_children(): chip.position.y = roundf(size.y * 0.5) - lift + chip.get_meta("drop")
		queue_redraw()
	func _draw() -> void:
		Ui.shade(self, Vector2(120, size.y * 0.5), Vector2(980, size.y * 0.95), 0.86)
		var base := roundf(size.y * 0.5) - lift - 72.0
		Ui.text(self, Vector2(Ui.EDGE - 10, base - 190), "BUG", 260, Ui.PAPER, "title")
		Ui.text(self, Vector2(Ui.EDGE - 10, base), "BANG", 260, Ui.GOLD, "title")
		Ui.text(self, Vector2(Ui.EDGE, base + 58), "Taktická řež v trávě. Strč, chyť, odpal.", 26, Ui.PAPER)
