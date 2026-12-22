class_name ResultScreen
extends Tray

signal done
signal again
var run: Run
var lost_all := false
var opened := ""        # name of the level this win unlocked
var once := Chip.new("Nová výprava", Vector2.ZERO, Vector2(280, 72), "solid")
var menu := Chip.new("Menu", Vector2.ZERO, Vector2(80, 72), "link")

func _ready() -> void:
	once.on_paper = run.finished == "win"
	menu.on_paper = once.on_paper
	once.pressed.connect(func(): again.emit())
	menu.pressed.connect(func(): done.emit())
	add_child(once)
	add_child(menu)

func _process(delta: float) -> void:
	super(delta)
	once.position = Vector2(Ui.EDGE, size.y - 200)
	menu.position = Vector2(Ui.EDGE + 324, size.y - 200)

func _draw() -> void:
	var won := run.finished == "win"
	tray()
	page(Rect2(72, 72, size.x - 144, size.y - 144), Ui.PAPER if won else Ui.INK)
	var ink := Ui.INK if won else Ui.PAPER
	var soft := Ui.QUIET if won else Ui.MUTED
	Ui.text(self, Vector2(Ui.EDGE - 6, 290), "Kolonie přežila" if won else "Zahrada padla", 184, ink, "title")
	var line := "Kudlanka je pryč a z kukel se zjara vylíhne nová generace." if won else ("Bez kukel nemá kolonie budoucnost. Zkus je krýt vlastním tělem." if lost_all else "Všichni brouci padli. Zapření někdy vydá víc než útok.")
	Ui.text(self, Vector2(Ui.EDGE, 384), line, 28, soft)
	Ui.text(self, Vector2(Ui.EDGE, 424), "Úroveň %s." % Defs.LEVELS[run.hard].name + (" Otevřela se úroveň %s." % opened if opened != "" else ""), 28, ink if opened != "" else soft, "bold" if opened != "" else "body")
	for index in run.heroes.size():
		var middle := Vector2(size.x - Ui.EDGE - 130 - (2 - index) * 290, 620)
		if won: specimen(run.heroes[index].kind, middle, 124, true)
		else:
			var face := Portraits.of(run.heroes[index].kind)
			if face != null: draw_texture_rect(face, Rect2(middle - Vector2(155, 155), Vector2(310, 310)), false, Color(0.45, 0.43, 0.4))
	var values := [["vyhnaných", run.stats.kills], ["nejdelší řetěz", run.stats.chain], ["bojů", run.stats.battles]]
	for index in 3:
		var x := Ui.EDGE + index * 250
		Ui.text(self, Vector2(x - 3, 650), str(values[index][1]), 104, ink, "title")
		Ui.text(self, Vector2(x, 696), values[index][0], 24, soft)
