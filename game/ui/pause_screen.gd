class_name PauseScreen
extends Control

signal closed
signal quit_run
var app: Node
var in_menu := false
var duel := false
var online := false
var cpu := false
var puzzle := false

const HELP := [
	["Cíl", "Ubraň kukly, dokud nevyprší tahy. Když padnou všechny kukly nebo všichni brouci, výprava končí."],
	["Akční body", "Osm na tah pro celou trojici. Pole stojí 1, výstup do svahu 2. Každý brouk jednou zaútočí nebo se zapře."],
	["Úmysly", "Červená pole nepřítel zasáhne po tvém tahu, „hrozí −1“ je ztráta života. Odstrč ho a zasáhne něco jiného."],
	["Terén", "Voda topí, hřebík bodá, nora vyplivne druhým koncem, míza lepí a hoří, mech tlumí nárazy. Po ledě odstrčený klouže, uhlíky pálí."],
	["Třesk", "Zásahy, nárazy a výbuchy nabíjejí čtvrté tlačítko. Plné odemkne zvláštní útok zdarma."],
]
const PUZZLE := [
	["Cíl", "Vyžeň z bojiště všechny nepřátele jedním tahem. Tvoje kukla to musí přežít."],
	["Akční body", "Máš jich jen pár. Pole stojí 1, výstup do svahu 2. Každý brouk zaútočí jednou, plný Třesk přidá útok zdarma."],
	["Hvězdy", "Jedna za vyřešení, druhá za nejmenší možný počet bodů."],
	["Znovu", "Pokusů je kolik chceš. Klávesa R vrátí všechno na začátek a Poradit prozradí další krok."],
]
const DUEL := [
	["Cíl", "Vyřaď soupeři všechny tři brouky, nebo mu znič obě kukly. Po dvanácti kolech rozhodnou zbylé životy."],
	["Akční body", "Osm na tah pro celou trojici, v úplně prvním tahu jen pět. Pole stojí 1, výstup do svahu 2."],
	["Kukly", "Zraní je Odhoz o 1, Stisk o 2, Výpad, střelba i brouk, který do nich narazí. Zvednout ani posunout nejdou."],
	["Obrana", "Zapřený brouk drží na místě až do tvého dalšího tahu a každý zásah ho bolí o 1 méně."],
]
const KEYS := [["1–4", "schopnosti"], ["Tab", "další brouk"], ["Mezerník", "konec tahu"], ["Z", "zpět o krok"], ["Pravé tlačítko", "zrušit"], ["Q  E", "otočit kameru"], ["Kolečko", "přiblížit"], ["C", "vystředit"], ["F11", "celá obrazovka"]]

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	var area := get_viewport_rect().size
	var back := Chip.new("Zpět do hry" if not in_menu else "Hotovo", Vector2(Ui.EDGE, area.y - 176), Vector2(260, 72))
	back.pressed.connect(func(): closed.emit())
	add_child(back)
	if not in_menu:
		var quit := Chip.new("Zpět na výběr" if puzzle else "Opustit zápas" if duel else "Opustit boj", Vector2(Ui.EDGE + 304, area.y - 176), Vector2(300, 72), "link")
		quit.sub = "Jiný hlavolam" if puzzle else ("Soupeř zůstane sám" if online else "Zápas na tebe počká v menu") if duel else "Výprava zůstane uložená"
		quit.pressed.connect(func(): quit_run.emit())
		add_child(quit)
	var knob := make_knob()
	for index in 3:
		var key: String = ["music", "sound", "tempo"][index]
		var slider := HSlider.new()
		slider.min_value = 0.5 if key == "tempo" else 0.0
		slider.max_value = 1.25 if key == "tempo" else 1.0
		slider.step = 0.05
		slider.value = app.settings[key]
		slider.position = Vector2(right() + 160, 756 + index * 52)
		slider.size = Vector2(area.x - Ui.EDGE - right() - 160, 28)
		slider.focus_mode = Control.FOCUS_NONE
		for part in [["slider", Color(Ui.PAPER, 0.22)], ["grabber_area", Ui.PAPER], ["grabber_area_highlight", Ui.GOLD]]:
			var bar := StyleBoxFlat.new()
			bar.bg_color = part[1]
			bar.set_corner_radius_all(2)
			bar.content_margin_top = 2
			bar.content_margin_bottom = 2
			slider.add_theme_stylebox_override(part[0], bar)
		for state in ["grabber", "grabber_highlight"]: slider.add_theme_icon_override(state, knob)
		slider.value_changed.connect(func(v): app.settings[key] = v; app.apply_settings())
		add_child(slider)

func make_knob() -> Texture2D:
	var picture := Image.create(22, 22, false, Image.FORMAT_RGBA8)
	for x in 22:
		for y in 22:
			picture.set_pixel(x, y, Color(Ui.PAPER, clampf(10.5 - Vector2(x - 10.5, y - 10.5).length(), 0, 1)))
	return ImageTexture.create_from_image(picture)

func right() -> float: return get_viewport_rect().size.x * 0.62

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Ui.INK, 1.0 if in_menu else 0.94))
	Ui.text(self, Vector2(Ui.EDGE - 4, 146), "Jak na to" if in_menu else "Pauza", 96, Ui.PAPER, "title")
	var y := 236.0
	var width := right() - Ui.EDGE - 96
	for entry in (PUZZLE + HELP.slice(3, 4) if puzzle else DUEL + HELP.slice(4) if duel else HELP):
		Ui.rule(self, Vector2(Ui.EDGE, y), width, Color(Ui.PAPER, 0.18))
		Ui.text(self, Vector2(Ui.EDGE, y + 44), entry[0], 30, Ui.GOLD, "head")
		Ui.block(self, Vector2(Ui.EDGE + 220, y + 44), entry[1], width - 220, 23, Ui.MUTED)
		y += 114
	y = 236.0
	width = size.x - Ui.EDGE - right()
	Ui.rule(self, Vector2(right(), y), width, Color(Ui.PAPER, 0.18))
	for entry in KEYS:
		Ui.text(self, Vector2(right(), y + 44), entry[0], 23, Ui.PAPER, "bold")
		Ui.text(self, Vector2(right() + 220, y + 44), entry[1], 23, Ui.MUTED)
		y += 48
	Ui.rule(self, Vector2(right(), 716), width, Color(Ui.PAPER, 0.18))
	Ui.text(self, Vector2(right(), 778), "Hudba", 23, Ui.PAPER, "bold")
	Ui.text(self, Vector2(right(), 830), "Zvuky", 23, Ui.PAPER, "bold")
	Ui.text(self, Vector2(right(), 882), "Rychlost", 23, Ui.PAPER, "bold")
