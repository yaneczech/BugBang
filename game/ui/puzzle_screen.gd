class_name PuzzleScreen
extends Tray
## Twenty-four riddles, three for every beetle, and the stars they brought.

signal back
signal play(index: int)
var best := {}          # id -> fewest action points it was solved with
var solved := -1        # just now
var used := 0
var spots: Array[Rect2] = []
var hover := -1
var away := Chip.new("Zpět", Vector2.ZERO, Vector2(80, 72), "link", true)
var next := Chip.new("Další hlavolam", Vector2.ZERO, Vector2(300, 72), "solid", true)

func _ready() -> void:
	away.pressed.connect(func(): back.emit())
	next.pressed.connect(func(): play.emit(upcoming()))
	add_child(away)
	add_child(next)
	if solved >= 0: Sfx.play("reward", 0.0, -4.0)

func stars(index: int) -> int:
	var riddle: Dictionary = Puzzles.LIST[index]
	if not best.has(riddle.id): return 0
	return 2 if int(best[riddle.id]) <= riddle.par else 1

## The first unsolved one after the last one played; none left means the first without both stars.
func upcoming() -> int:
	for want in [1, 2]:
		for step in Puzzles.LIST.size():
			var index := (maxi(solved, 0) + step + (1 if solved >= 0 else 0)) % Puzzles.LIST.size()
			if stars(index) < want: return index
	return 0

func _process(delta: float) -> void:
	super(delta)
	next.position = Vector2(size.x - Ui.EDGE - 300, 88)
	next.caption = "Další hlavolam" if solved >= 0 else "Hrát"
	away.position = Vector2(size.x - Ui.EDGE - 420, 88)
	hover = find(get_local_mouse_position())
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if hover >= 0 else CURSOR_ARROW

func find(at: Vector2) -> int:
	for index in spots.size():
		if spots[index].has_point(at): return index
	return -1

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and find(event.position) >= 0:
		Sfx.play("turn")
		play.emit(find(event.position))

func line() -> String:
	if hover >= 0:
		var riddle: Dictionary = Puzzles.LIST[hover]
		var about := "%s. %s" % [riddle.title, Puzzles.TIERS[riddle.tier][1]]
		if riddle.bang > 0: about += " Třesk je nabitý."
		if stars(hover) == 1: about += " Vyřešeno za %s, jde to i za %d." % [points(int(best[riddle.id])), riddle.par]
		elif stars(hover) == 2: about += " Vyřešeno za %s, lépe to nejde." % points(int(best[riddle.id]))
		return about
	if solved >= 0:
		var riddle: Dictionary = Puzzles.LIST[solved]
		return "%s: vyřešeno za %s. %s" % [riddle.title, points(used), "Lépe to nejde!" if used <= riddle.par else "Jde to i za %d." % riddle.par]
	return "Vyžeň všechny nepřátele jedním tahem. Druhá hvězda je za nejmenší možný počet bodů."

static func points(amount: int) -> String:
	return "%d %s" % [amount, "bod" if amount == 1 else "body" if amount in [2, 3, 4] else "bodů"]

func _draw() -> void:
	tray()
	page(Rect2(72, 220, size.x - 144, size.y - 256))
	heading("Hlavolamy", line())
	var total := 0
	for index in Puzzles.LIST.size(): total += stars(index)
	var x := Ui.EDGE + Ui.wide("Hlavolamy", 96, "title") + 48.0
	Ui.icon(self, "star", Vector2(x + 24, 114), 27, Ui.INK)
	Ui.text(self, Vector2(x + 64, 134), "%d z %d" % [total, Puzzles.LIST.size() * 2], 52, Ui.INK, "head")
	spots.clear()
	var left := Ui.EDGE + 150.0
	var wide := (size.x - Ui.EDGE - left + 24.0) / 8.0
	var tall := (size.y - 256.0 - 24.0) / 3.0
	for tier in 3:
		var top := 232.0 + tier * tall
		if tier > 0: Ui.rule(self, Vector2(Ui.EDGE, top), size.x - Ui.EDGE * 2.0)
		Ui.text(self, Vector2(Ui.EDGE, top + tall * 0.5 - 4), Puzzles.TIERS[tier][0], 34, Ui.INK, "head")
		Ui.text(self, Vector2(Ui.EDGE, top + tall * 0.5 + 28), ["lehké", "střední", "těžké"][tier], 21, Ui.QUIET)
	for index in Puzzles.LIST.size():
		var riddle: Dictionary = Puzzles.LIST[index]
		var rect := Rect2(left + (index % 8) * wide, 232 + (index / 8) * tall, wide, tall)
		spots.append(rect.grow_individual(-4, -8, -4, -8))
		if index == hover: Ui.fill(self, spots[-1], Color(Ui.INK, 0.06), 12)
		var got := stars(index)
		var radius := minf(76.0, tall * 0.29)
		var middle := Vector2(rect.get_center().x, rect.position.y + radius + 26)
		var pop := 0.0
		if index == solved: pop = 14.0 * exp(-time * 3.0) * absf(sin(time * 9.0))
		if riddle.tier == 2:
			specimen(riddle.pair, middle + Vector2(radius * 0.62, -radius * 0.26), radius * 0.66, got > 0)
		specimen(riddle.hero, middle - Vector2(radius * 0.3 if riddle.tier == 2 else 0.0, 0), radius * (0.9 if riddle.tier == 2 else 1.0) + pop + (4.0 if index == hover else 0.0), got > 0)
		Ui.text(self, Vector2(rect.position.x, middle.y + radius + 36), riddle.title, Chip.fit(riddle.title, 25, wide - 8), Ui.INK, "head", HORIZONTAL_ALIGNMENT_CENTER, wide)
		for i in 2:
			var fresh: float = 1.0 + (1.2 * exp(-maxf(0.0, time - 0.35 - i * 0.3) * 5.0) if index == solved and i < got else 0.0)
			var at := Vector2(rect.get_center().x - 15 + i * 30, middle.y + radius + 60)
			Ui.icon(self, "star", at, 11.0, Ui.LINE)
			if i < got and (index != solved or time > 0.35 + i * 0.3): Ui.icon(self, "star", at, 11.0 * fresh, Color("e09a00"))
