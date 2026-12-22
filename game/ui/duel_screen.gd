class_name DuelScreen
extends Tray
## Result of a match between two players.

signal done
signal again
var battle: Battle
var mine := -1          # my side online, -1 on a shared computer
var note := ""
var rival := ""         # level of the computer
var once := Chip.new("Odveta", Vector2.ZERO, Vector2(280, 72), "solid", true)
var menu := Chip.new("Menu", Vector2.ZERO, Vector2(80, 72), "link", true)

func _ready() -> void:
	once.pressed.connect(func(): again.emit())
	menu.pressed.connect(func(): done.emit())
	add_child(once)
	add_child(menu)

func _process(delta: float) -> void:
	super(delta)
	once.position = Vector2(Ui.EDGE, size.y - 200)
	menu.position = Vector2(Ui.EDGE + 324, size.y - 200)

func _draw() -> void:
	tray()
	page(Rect2(72, 72, size.x - 144, size.y - 144))
	var who := battle.winner
	var title: String = "Remíza" if who == 2 else "Vyhráli %s" % Ui.SIDE_NAMES[who]
	if mine >= 0 and who < 2: title = "Vyhrál jsi" if who == mine else "Prohrál jsi"
	Ui.text(self, Vector2(Ui.EDGE - 6, 290), title, 184, Ui.INK, "title")
	var line := "Obě kolonie jsou na tom stejně. Zahrada je zatím neutrální."
	if who < 2:
		var beaten := 1 - who
		if battle.team(beaten).is_empty(): line = "Soupeři nezbyl jediný brouk."
		elif battle.nests(beaten).is_empty(): line = "Soupeři padly obě kukly."
		else: line = "Došla kola, rozhodly zbylé životy."
	if rival != "": line = "Počítač, úroveň %s. " % rival + (line if who == mine or who == 2 else {"Soupeři nezbyl jediný brouk.": "Nezbyl ti jediný brouk.", "Soupeři padly obě kukly.": "Padly ti obě kukly."}.get(line, line))
	Ui.text(self, Vector2(Ui.EDGE, 384), line, 28, Ui.QUIET)
	var values := [["životy žlutí : modří", "%d : %d" % [battle.strength(0), battle.strength(1)]], ["kol", battle.turn], ["nejdelší řetěz", battle.best_chain]]
	for index in 3:
		var x: float = Ui.EDGE + [0, 330, 500][index]
		Ui.text(self, Vector2(x - 3, 650), str(values[index][1]), 104, Ui.INK, "title")
		Ui.text(self, Vector2(x, 696), values[index][0], 24, Ui.QUIET)
	var show := who if who < 2 else 0
	var kinds := battle.units.filter(func(u): return u.team == show).map(func(u): return u.kind)
	for index in kinds.size():
		specimen(kinds[index], Vector2(size.x - Ui.EDGE - 130 - (2 - index) * 290, 620), 124, true, Color.WHITE, show)
	if note != "": Ui.text(self, Vector2(Ui.EDGE + 480, size.y - 154), note, 24, Ui.BRICK, "bold")
