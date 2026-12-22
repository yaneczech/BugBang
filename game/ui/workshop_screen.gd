class_name WorkshopScreen
extends Tray
## Doubles as the reward screen (one free part) and as the workshop stop (buy, repair).

signal done
var run: Run
var prize := {}
var offers: Array = []
var free_picks := 0
var focus := 0
var picked := ""
var viewport := SubViewport.new()
var bug: BugActor
var spin := -0.6
var part_rects := {}
var hero_rects: Array[Rect2] = []
var go := Chip.new("Na mapu", Vector2.ZERO, Vector2(210, 72), "solid", true)
var fix := Chip.new("Opravit o 2", Vector2.ZERO, Vector2(210, 72), "solid", true)
var note := ""
var note_bad := false
var hover := ""
const REPAIR := 25

func _ready() -> void:
	offers = run.offers(3 if not prize.is_empty() else 5, 3 if not prize.is_empty() else 8)
	free_picks = 1 if not prize.is_empty() else 0
	viewport.size = Vector2i(1000, 760)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	add_child(viewport)
	Portraits.light_up(viewport)
	var camera := Camera3D.new()
	camera.fov = 24
	viewport.add_child(camera)
	camera.look_at_from_position(Vector3(0, 3.6, 5.0), Vector3(0, 0.35, 0))
	go.pressed.connect(func(): done.emit())
	fix.sub = "za %d smaltu" % REPAIR
	fix.pressed.connect(repair)
	add_child(go)
	add_child(fix)
	show_bug()
	if not prize.is_empty(): Sfx.play("reward")

func show_bug() -> void:
	if bug != null: bug.queue_free()
	bug = BugActor.new()
	viewport.add_child(bug)
	bug.setup(run.heroes[focus].kind)
	bug.scale = Vector3.ONE * 1.0
	bug.yaw = spin
	bug.yaw_target = spin
	bug.plant_all()

func _process(delta: float) -> void:
	super(delta)
	spin += delta * 0.35
	bug.yaw = spin
	bug.yaw_target = spin
	bug.plant_all()
	go.position = Vector2(size.x - 72 - 40 - 210, size.y - 146)
	fix.position = Vector2(size.x * 0.53 - 258, 742)
	var hero: Dictionary = run.heroes[focus]
	fix.visible = prize.is_empty()
	fix.disabled = run.enamel < REPAIR or hero.hp >= hero.max
	hover = ""
	for part in part_rects:
		if part_rects[part].has_point(get_local_mouse_position()): hover = part

func repair() -> void:
	var hero: Dictionary = run.heroes[focus]
	run.enamel -= REPAIR
	hero.hp = mini(hero.max, hero.hp + 2)
	Sfx.play("reward", 0.0, -6.0)
	bug.cheer()

func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT): return
	for index in hero_rects.size():
		if hero_rects[index].has_point(event.position):
			focus = index
			Sfx.play("select")
			show_bug()
			return
	for part in part_rects:
		if part_rects[part].has_point(event.position):
			take(part)
			return

func take(part: String) -> void:
	var data: Dictionary = Defs.PARTS[part]
	var hero: Dictionary = run.heroes[focus]
	if not run.fits(part, hero.kind):
		# A part made for one species goes straight to it.
		for index in run.heroes.size():
			if run.fits(part, run.heroes[index].kind): focus = index
		hero = run.heroes[focus]
		show_bug()
	var price: int = 0 if free_picks > 0 else data.price
	if run.enamel < price or (free_picks == 0 and not prize.is_empty()):
		note = "Zdarma je jen jeden díl." if not prize.is_empty() else "Na tohle nemáš dost smaltu."
		note_bad = true
		Sfx.play("deny")
		return
	run.enamel -= price
	free_picks = maxi(0, free_picks - 1)
	run.equip(part, hero.kind)
	offers.erase(part)
	part_rects.clear()
	note_bad = false
	note = "%s má nový díl: %s." % [Defs.HEROES[hero.kind].name, data.name]
	Sfx.play("equip")
	bug.cheer()

func _draw() -> void:
	tray()
	var shop := prize.is_empty()
	heading("Dílna" if shop else "Kořist", "Vyber brouka, pak díl." if shop else "Jeden díl je zdarma.")
	purse(run.enamel)
	var hero: Dictionary = run.heroes[focus]
	var data: Dictionary = Defs.HEROES[hero.kind]
	var left := size.x * 0.53
	draw_texture_rect(viewport.get_texture(), Rect2(left * 0.5 + 20 - 465, 152, 930, 707), false)
	# What the beetle wears now, as captions beside the specimen.
	var y := 268.0
	for slot in Defs.SLOTS:
		var part: String = hero.parts.get(slot, "")
		var has := part != ""
		Ui.icon(self, slot, Vector2(Ui.EDGE + 14, y - 6), 14, Color(Ui.INK, 1.0 if has else 0.4))
		Ui.text(self, Vector2(Ui.EDGE + 44, y), Defs.PARTS[part].name if has else Defs.SLOTS[slot], 22, Color(Ui.INK, 1.0 if has else 0.5), "bold" if has else "body")
		y += 42
	Ui.text(self, Vector2(Ui.EDGE, 748), data.name, 64, Ui.INK, "name")
	Ui.text(self, Vector2(Ui.EDGE, 784), data.latin, 27, Color("4a3f2a"), "latin")
	Ui.pips(self, Vector2(Ui.EDGE, 806), hero.hp, hero.max, Ui.INK, Color(Ui.INK, 0.2), 24, 7, 5)
	hero_rects.clear()
	Ui.plate(self, Rect2(72, size.y - 196, left - 120, 136), Ui.INK, Color(Ui.PAPER, 0.25), 14)
	var w := (left - 168) / run.heroes.size()
	for index in run.heroes.size():
		var entry: Dictionary = run.heroes[index]
		var rect := Rect2(96 + index * w, size.y - 186, w - 8, 116)
		hero_rects.append(rect)
		if index == focus: Ui.fill(self, rect, Color("38321f"), 9)
		Ui.badge(self, entry.kind, rect.position + Vector2(58, rect.size.y * 0.5), 38)
		Ui.text(self, rect.position + Vector2(116, 54), Defs.HEROES[entry.kind].name, 30, Ui.GOLD if index == focus else Ui.PAPER, "head")
		Ui.pips(self, rect.position + Vector2(116, 70), entry.hp, entry.max, Ui.GOLD if index == focus else Ui.PAPER, Color(Ui.PAPER, 0.2), 14, 6)
	var width := size.x - left - 72
	page(Rect2(left, 216, width, size.y - 276))
	var x := left + 40
	width -= 80
	y = 244.0
	if not shop:
		Ui.text(self, Vector2(x, 306), "+%d" % (prize.base + prize.cocoons + prize.style), 76, Ui.INK, "title")
		Ui.text(self, Vector2(x + 150, 276), "Vítězství %d, kukly %d, řetězení %d" % [prize.base, prize.cocoons, prize.style], 22, Ui.INK, "bold")
		Ui.text(self, Vector2(x + 150, 306), "Každý brouk si odpočinul o 1 život.", 21, Ui.QUIET)
		y = 340.0
	var first := true
	for part in offers:
		var item: Dictionary = Defs.PARTS[part]
		var fits := run.fits(part, hero.kind)
		var rect := Rect2(left + 16, y, width + 48, 106)
		part_rects[part] = rect
		if hover == part: Ui.fill(self, rect.grow(-3), Ui.SHELL, 8)
		elif not first: Ui.rule(self, Vector2(x, y), width)
		first = false
		var ink := Color(Ui.INK, 1.0 if fits else 0.42)
		Ui.icon(self, item.slot, Vector2(x + 20, y + 53), 19, ink)
		Ui.text(self, Vector2(x + 66, y + 46), item.name, 32, ink, "head")
		Ui.block(self, Vector2(x + 66, y + 76), item.text, width - 250, 20, Ui.QUIET)
		var free := free_picks > 0
		var able: bool = free or (shop and run.enamel >= item.price)
		Ui.text(self, Vector2(x, y + 46), "zdarma" if free else (str(item.price) if shop else ""), 32, Color(Ui.INK, 1.0 if able else 0.35), "head", HORIZONTAL_ALIGNMENT_RIGHT, width)
		if item.has("for"): Ui.text(self, Vector2(x, y + 76), Defs.HEROES[item["for"]].name, 20, Ui.QUIET, "body", HORIZONTAL_ALIGNMENT_RIGHT, width)
		y += 106
	if note != "": Ui.text(self, Vector2(x, size.y - 104), note, Chip.fit(note, 21, width - 250), Ui.BRICK if note_bad else Ui.INK, "bold")
