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

const TABS := ["Grafika", "Zvuk a hra", "Jak hrát", "Ovládání"]
const PANEL := 1100.0      # the rest of the window stays free, so every choice is seen at once
const TOP := 262.0
const ROW := 66.0
var tab := 0
var tabs: Array[Chip] = []
var rows: Array = []       # [label, y] of the open tab
var knob := make_knob()
var page: Control

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	var x := Ui.EDGE
	for i in TABS.size():
		var chip := Chip.new(TABS[i], Vector2(x, 180), Vector2(100, 46), "link")
		chip.pressed.connect(open.bind(i))
		add_child(chip)
		tabs.append(chip)
		x += chip.size.x + 44
	var back := Chip.new("Zpět do hry" if not in_menu else "Hotovo", Vector2(Ui.EDGE, 0), Vector2(260, 72))
	back.pressed.connect(func(): closed.emit())
	add_child(back)
	var foot: Array[Chip] = [back]
	if not in_menu:
		var quit := Chip.new("Zpět na výběr" if puzzle else "Opustit zápas" if duel else "Opustit boj", Vector2(Ui.EDGE + 304, 0), Vector2(300, 72), "link")
		quit.sub = "Jiný hlavolam" if puzzle else ("Soupeř zůstane sám" if online else "Zápas na tebe počká v menu") if duel else "Výprava zůstane uložená"
		quit.pressed.connect(func(): quit_run.emit())
		add_child(quit)
		foot.append(quit)
	var settle := func():
		for chip in foot: chip.position.y = size.y - 150
		queue_redraw()
	resized.connect(settle)
	settle.call()
	open(0 if in_menu else 2)

func open(index: int) -> void:
	tab = index
	rows.clear()
	if page != null: page.queue_free()
	page = Control.new()
	page.mouse_filter = MOUSE_FILTER_IGNORE
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(page)
	if tab == 0:
		# The window may have been switched by the system in the meantime.
		app.settings.full = int(get_window().mode == Window.MODE_FULLSCREEN)
		Graphics.now.full = app.settings.full
		var preset := choice("Kvalita", ["Úsporná", "Vyvážená", "Nejlepší", "Vlastní"], Graphics.level(), func(i):
			for k in Graphics.KEYS.size(): app.settings[Graphics.KEYS[k]] = Graphics.LEVELS[i][k]
			app.apply_settings()
			open(0))
		preset.locked = Graphics.LEVELS.size()
		pick("Ostrost obrazu", "sharp", ["Podle výkonu", "100 %", "75 %", "50 %"])
		pick("Stíny", "shadows", ["Vypnuté", "Jednoduché", "Jemné"], preset)
		pick("Vyhlazení hran", "edges", ["Vypnuté", "2×", "4×"], preset)
		pick("Stíny v koutech", "corners", ["Vypnuté", "Zapnuté"], preset)
		pick("Rozostření v dálce", "blur", ["Vypnuté", "Zapnuté"], preset)
		pick("Zobrazení", "full", ["V okně", "Celá obrazovka"])
		pick("Snímky za sekundu", "fps", ["Podle displeje", "60", "30"])
		pick("Počítadlo snímků", "counter", ["Skryté", "Viditelné"])
	elif tab == 1:
		slide("Hudba", "music", 0.0, 1.0)
		slide("Zvuky", "sound", 0.0, 1.0)
		slide("Rychlost boje", "tempo", 0.5, 1.25)
		pick("Otřesy kamery", "shaking", ["Vypnuté", "Jemné", "Plné"])
		action("Rady pro začátek", "Ukázat znovu", "Ukážou se", func():
			for key in ["coached", "coached_duel", "coached_puzzle"]: app.settings[key] = false
			app.apply_settings())
		action("Všechna nastavení", "Vrátit výchozí", "Vráceno", func():
			app.default_settings()
			open(1))
	queue_redraw()

func line(label: String) -> Rect2:
	var y := TOP + rows.size() * ROW
	rows.append([label, y])
	return Rect2(Ui.EDGE + 280, y + 11, PANEL - 64 - Ui.EDGE - 280, 44)

func choice(label: String, words: Array, index: int, act: Callable) -> Choice:
	var place := line(label)
	var one := Choice.new(words, index, place.position, place.size)
	one.picked.connect(act)
	page.add_child(one)
	return one

func pick(label: String, key: String, words: Array, preset: Choice = null) -> void:
	choice(label, words, Graphics.now[key], func(i):
		app.settings[key] = i
		app.apply_settings()
		if key == "full": Graphics.frame(get_window())
		if preset != null:
			preset.chosen = Graphics.level()
			preset.queue_redraw())

func action(label: String, words: String, done: String, act: Callable) -> void:
	var place := line(label)
	var chip := Chip.new(words, place.position, Vector2(260, 44), "quiet")
	chip.font_size = 24
	chip.pressed.connect(func(): chip.caption = done; act.call())
	page.add_child(chip)

func slide(label: String, key: String, low: float, high: float) -> void:
	var place := line(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.value = app.settings[key]
	slider.position = place.position + Vector2(0, 8)
	slider.size = Vector2(place.size.x - 96, 28)
	slider.focus_mode = Control.FOCUS_NONE
	for part in [["slider", Color(Ui.PAPER, 0.22)], ["grabber_area", Ui.PAPER], ["grabber_area_highlight", Ui.GOLD]]:
		var bar := StyleBoxFlat.new()
		bar.bg_color = part[1]
		bar.set_corner_radius_all(2)
		bar.content_margin_top = 2
		bar.content_margin_bottom = 2
		slider.add_theme_stylebox_override(part[0], bar)
	for state in ["grabber", "grabber_highlight"]: slider.add_theme_icon_override(state, knob)
	slider.value_changed.connect(func(v): app.settings[key] = v; app.apply_settings(); queue_redraw())
	page.add_child(slider)
	rows[-1].append(key)

func make_knob() -> Texture2D:
	var picture := Image.create(22, 22, false, Image.FORMAT_RGBA8)
	for x in 22:
		for y in 22:
			picture.set_pixel(x, y, Color(Ui.PAPER, clampf(10.5 - Vector2(x - 10.5, y - 10.5).length(), 0, 1)))
	return ImageTexture.create_from_image(picture)

func _draw() -> void:
	draw_rect(Rect2(0, 0, PANEL, size.y), Ui.INK)
	Ui.text(self, Vector2(Ui.EDGE - 4, 146), "Nastavení" if in_menu else "Pauza", 96, Ui.PAPER, "title")
	var width := PANEL - 64 - Ui.EDGE
	Ui.rule(self, Vector2(Ui.EDGE, 236), width, Color(Ui.PAPER, 0.18))
	Ui.rule(self, Vector2(tabs[tab].position.x, 234), tabs[tab].size.x - 8, Ui.GOLD, 5)
	for row in rows:
		Ui.text(self, Vector2(Ui.EDGE, row[1] + 41), row[0], 25, Ui.PAPER, "bold")
		if row.size() > 2:
			Ui.text(self, Vector2(PANEL - 64 - 90, row[1] + 41), "%d %%" % roundi(app.settings[row[2]] * 100), 23, Ui.MUTED, "body", HORIZONTAL_ALIGNMENT_RIGHT, 90)
	if tab == 2:
		var y := TOP
		for entry in (PUZZLE + HELP.slice(3, 4) if puzzle else DUEL + HELP.slice(4) if duel else HELP):
			if y > TOP: Ui.rule(self, Vector2(Ui.EDGE, y), width, Color(Ui.PAPER, 0.18))
			Ui.text(self, Vector2(Ui.EDGE, y + 44), entry[0], 30, Ui.GOLD, "head")
			Ui.block(self, Vector2(Ui.EDGE + 220, y + 44), entry[1], width - 220, 23, Ui.MUTED)
			y += 118
	elif tab == 3:
		for i in KEYS.size():
			Ui.text(self, Vector2(Ui.EDGE, TOP + 41 + i * 58), KEYS[i][0], 25, Ui.PAPER, "bold")
			Ui.text(self, Vector2(Ui.EDGE + 280, TOP + 41 + i * 58), KEYS[i][1], 25, Ui.MUTED)
