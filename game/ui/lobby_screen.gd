class_name LobbyScreen
extends Tray
## Online match: one player opens the game, the other types the address.

signal back
signal ready_to_pick
var app: Node
var note := ""
var note_bad := false
var state := ""        # "", "host", "join"
var open_chip := Chip.new("Založit zápas", Vector2.ZERO, Vector2(280, 76), "solid", true)
var join_chip := Chip.new("Připojit se", Vector2.ZERO, Vector2(280, 76), "solid", true)
var away := Chip.new("Zpět", Vector2.ZERO, Vector2(80, 72), "link", true)
var address := LineEdit.new()

func _ready() -> void:
	open_chip.pressed.connect(open)
	join_chip.pressed.connect(join)
	away.pressed.connect(func(): back.emit())
	address.placeholder_text = "například 192.168.1.20"
	address.max_length = 60
	address.add_theme_font_override("font", Ui.font("head"))
	address.add_theme_font_size_override("font_size", 40)
	for key in ["font_color", "caret_color"]: address.add_theme_color_override(key, Ui.INK)
	address.add_theme_color_override("font_placeholder_color", Color(Ui.QUIET, 0.7))
	var line := StyleBoxFlat.new()
	line.bg_color = Color.TRANSPARENT
	line.border_color = Ui.INK
	line.border_width_bottom = 3
	for key in ["normal", "focus", "read_only"]: address.add_theme_stylebox_override(key, line)
	address.text_submitted.connect(func(_t): join())
	for node in [open_chip, join_chip, away, address]: add_child(node)

func say(text: String, bad := false) -> void:
	note = text
	note_bad = bad

func open() -> void:
	if begin("host") and not app.link.host():
		app.drop_link(); state = ""
		say("Zápas se nepodařilo založit. Neběží už hra v jiném okně?", true)

func join() -> void:
	var target := address.text.strip_edges()
	if target == "":
		say("Napiš adresu, kterou vidí soupeř u sebe.", true)
		return
	if begin("join") and not app.link.join(target):
		app.drop_link(); state = ""
		say("Tahle adresa nevypadá správně.", true)

func begin(what: String) -> bool:
	if state != "":
		app.drop_link(); state = ""; say("")
		return false
	state = what
	say("Čekám na soupeře…" if what == "host" else "Připojuji…")
	app.make_link()
	app.link.joined.connect(func(): ready_to_pick.emit())
	app.link.lost.connect(func(why): state = ""; app.drop_link(); say(why, true))
	return true

func _process(delta: float) -> void:
	super(delta)
	var half := size.x * 0.5
	away.position = Vector2(size.x - Ui.EDGE - 60, 88)
	open_chip.position = Vector2(Ui.EDGE, 760)
	open_chip.caption = "Zrušit" if state == "host" else "Založit zápas"
	open_chip.disabled = state == "join"
	join_chip.position = Vector2(half + 56, 760)
	join_chip.caption = "Zrušit" if state == "join" else "Připojit se"
	join_chip.disabled = state == "host"
	address.position = Vector2(half + 56, 530)
	address.size = Vector2(half - Ui.EDGE - 56, 72)
	address.editable = state == ""

func _draw() -> void:
	tray()
	heading("Online zápas", "Dva počítače, jedna zahrada.")
	page(Rect2(72, 236, size.x - 144, size.y - 308))
	var half := size.x * 0.5
	var w := half - Ui.EDGE - 56
	draw_line(Vector2(half, 300), Vector2(half, size.y - 230), Ui.LINE, 2.0)
	Ui.text(self, Vector2(Ui.EDGE, 356), "Zakládám", 56, Ui.INK, "title")
	Ui.block(self, Vector2(Ui.EDGE, 408), "Založ zápas a řekni soupeři svou adresu. Ve stejné síti stačí tahle:", w, 24, Ui.QUIET)
	var y := 584.0
	for one in Link.addresses().slice(0, 2):
		Ui.text(self, Vector2(Ui.EDGE, y), one, 60, Ui.INK, "head")
		y += 70
	if y < 600: Ui.text(self, Vector2(Ui.EDGE, y), "Počítač není v síti", 40, Ui.QUIET, "head")
	Ui.text(self, Vector2(half + 56, 356), "Přidávám se", 56, Ui.INK, "title")
	Ui.block(self, Vector2(half + 56, 408), "Napiš adresu, kterou ti soupeř nadiktuje.", w, 24, Ui.QUIET)
	Ui.text(self, Vector2(Ui.EDGE, size.y - 116), note if note != "" else "Přes internet musí mít zakladatel na routeru přesměrovaný port %d (UDP)." % Link.PORT, 24, Ui.BRICK if note_bad else Ui.INK, "bold" if note != "" else "body")
