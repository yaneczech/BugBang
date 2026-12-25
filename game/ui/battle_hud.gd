class_name BattleHud
extends Control
## Everything drawn over the battlefield.

var view: BattleView
var chips: Array[Chip] = []
var end_chip: Chip
var undo_chip: Chip
var clue_chip: Chip        # puzzle: asks for a hint
var pops: Array[Dictionary] = []
var banner_text := ""
var banner_color := Ui.GOLD
var banner_time := 0.0
var banner_length := 1.0
var chain_count := 0
var chain_time := 0.0
var time := 0.0
var hint := ""
var coach := -1
var cards: Array = []      # [Rect2, BugUnit]
const BAR_Y := 936.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	for index in 4:
		var chip := Chip.new("", Vector2.ZERO, Vector2(116, 150), "tile")
		chip.key_hint = str(index + 1)
		chip.pressed.connect(func(): view.choose_skill(skill_list()[index]))
		add_child(chip)
		chips.append(chip)
	end_chip = Chip.new("Konec tahu", Vector2.ZERO, Vector2(230, 76))
	end_chip.font_size = 34
	end_chip.pressed.connect(func(): view.end_turn())
	add_child(end_chip)
	undo_chip = Chip.new("", Vector2.ZERO, Vector2(76, 76), "quiet")
	undo_chip.icon_name = "undo"
	undo_chip.pressed.connect(func(): view.undo())
	add_child(undo_chip)
	clue_chip = Chip.new("Poradit", Vector2.ZERO, Vector2(150, 76), "quiet")
	clue_chip.font_size = 28
	clue_chip.pressed.connect(func(): view.clue = mini(view.clue + 1, 3); view.refresh())
	add_child(clue_chip)

func skill_list() -> Array:
	if view.selected == null: return []
	var hero: Dictionary = Defs.HEROES[view.selected.kind]
	return hero.skills + ["brace", hero.ult]

func popup(at: Vector3, text: String, color: Color, size_value := 40) -> void:
	pops.append({"at": at, "text": text, "color": color, "size": size_value, "age": 0.0, "side": randf_range(-14, 14)})

func banner(text: String, color: Color, length := 1.0) -> void:
	banner_text = text
	banner_color = color
	banner_time = length
	banner_length = length
	chain_time = 0.0

func chain(count: int) -> void:
	chain_count = count
	chain_time = 1.5

func _process(delta: float) -> void:
	time += delta
	banner_time = maxf(0.0, banner_time - delta)
	chain_time = maxf(0.0, chain_time - delta)
	for pop in pops: pop.age += delta
	pops = pops.filter(func(p): return p.age < 1.0)
	var center := size.x * 0.5
	var list := skill_list()
	var width := 4 * 140.0 - 24.0
	for index in chips.size():
		var chip := chips[index]
		chip.position = Vector2(center - width * 0.5 + index * 140.0, size.y - 184)
		chip.visible = index < list.size() and not view.over
		if not chip.visible: continue
		var id: String = list[index]
		chip.icon_name = id
		chip.sub = Defs.SKILLS[id].name
		chip.cost = view.battle.skill_cost(view.selected, id)
		chip.active = view.skill == id
		chip.disabled = view.busy or not view.battle.can_use(view.selected, id)
		chip.charge = float(view.battle.bang) / Defs.BANG_MAX if Defs.SKILLS[id].get("ult", false) else -1.0
	end_chip.position = Vector2(size.x - 266, size.y - 112)
	undo_chip.position = Vector2(size.x - 358, size.y - 112)
	end_chip.disabled = view.busy or not view.my_turn()
	end_chip.caption = "Konec tahu" if view.my_turn() else ("Hraje počítač" if view.cpu >= 0 else "Hraje soupeř")
	# Nothing useful left to do: the button itself says so.
	end_chip.hot = view.battle.ap <= 0 or view.battle.team(view.battle.side).all(func(u): return u.acted)
	if view.battle.puzzle:
		end_chip.caption = "Znovu"
		end_chip.hot = view.spent()
	clue_chip.visible = view.battle.puzzle and not view.over and coach < 0
	clue_chip.position = Vector2(size.x - 524, size.y - 112)
	clue_chip.disabled = view.busy or view.clue >= 3 or view.next_blow().is_empty()
	end_chip.visible = not view.over
	undo_chip.visible = not view.over
	undo_chip.disabled = view.busy or not view.my_turn() or view.history.is_empty()
	watch_lesson()
	queue_redraw()

func project(at: Vector3) -> Vector2:
	return view.stage.camera.unproject_position(at)

func _draw() -> void:
	if view.battle == null: return
	if not view.busy and not view.over:
		draw_intents()
		draw_preview()
	draw_units()
	draw_pops()
	if view.over: return
	draw_status()
	draw_team()
	draw_bar()
	draw_info()
	draw_clue()
	draw_coach()
	draw_banner()

func _gui_input(_event: InputEvent) -> void:
	pass

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not view.busy and not view.paused:
		for card in cards:
			if card[0].has_point(event.position) and card[1].team == view.battle.side:
				view.select(card[1])
				get_viewport().set_input_as_handled()

# --- in the world ------------------------------------------------------------

func ground_shape(points: Array, height: float) -> PackedVector2Array:
	var shape := PackedVector2Array()
	for p in points: shape.append(project(Vector3(p.x, height, p.y)))
	return shape

func draw_intents() -> void:
	var state := view.preview if view.preview != null else view.battle
	for foe in state.team(BugUnit.ENEMY):
		if foe.intent.is_empty(): continue
		var hits := state.intent_cells(foe)
		if hits.is_empty(): continue
		var hot := view.hover == foe.pos
		var color := Color(Ui.RED, 1.0 if hot else 0.86)
		var from := Hex.to_world(foe.pos)
		match foe.intent.kind:
			"blast": continue
			"scythe":
				for cell in hits: ground_arrow(from, Hex.to_world(cell), color, 0.16, view.ground(foe.pos).y)
			_:
				ground_arrow(from, Hex.to_world(hits[-1]), color, 0.17, maxf(view.ground(foe.pos).y, view.ground(hits[-1]).y))

func ground_arrow(from: Vector2, to: Vector2, color: Color, width: float, height: float) -> void:
	var d := (to - from).normalized()
	var n := d.orthogonal()
	var a := from + d * 0.72
	var b := to - d * (0.42 if from.distance_to(to) > 2.0 else 0.50)
	var neck := b - d * 0.34
	var shape := ground_shape([a + n * width * 0.4, neck + n * width, neck + n * width * 2.0, b, neck - n * width * 2.0, neck - n * width, a - n * width * 0.4], height + 0.10)
	if Geometry2D.triangulate_polygon(shape).is_empty(): return
	draw_colored_polygon(shape, color)
	shape.append(shape[0])
	draw_polyline(shape, color, 1.0, true)

func draw_preview() -> void:
	if view.preview == null: return
	for unit in view.preview.units:
		var now := view.battle.unit_by_id(unit.id)
		if now == null or not now.alive: continue
		if now.pos != unit.pos and view.selected != null and unit.id != view.selected.id:
			var a := project(view.ground(now.pos) + Vector3(0, 0.35, 0))
			var b := project(view.ground(unit.pos) + Vector3(0, 0.25, 0))
			var mid := (a + b) * 0.5 - Vector2(0, 46)
			var curve := PackedVector2Array()
			for i in 17:
				var t := i / 16.0
				curve.append(a.lerp(mid, t).lerp(mid.lerp(b, t), t))
			draw_polyline(curve, Color(Ui.INK, 0.55), 8.0, true)
			draw_polyline(curve, Ui.PAPER, 4.0, true)
			var d := (curve[16] - curve[13]).normalized()
			draw_colored_polygon(PackedVector2Array([b + d * 10, b - d * 14 + d.orthogonal() * 12, b - d * 14 - d.orthogonal() * 12]), Ui.PAPER)
		if not unit.alive:
			var p := project(view.ground(unit.pos) + Vector3(0, 0.5, 0))
			var ours: bool = unit.team == view.battle.side or (unit.kind == "cocoon" and unit.owner in [-1, view.battle.side])
			draw_circle(p, 21, Ui.RED if ours else Ui.PAPER, true, -1.0, true)
			Ui.icon(self, "battle", p, 13, Ui.INK)

func draw_units() -> void:
	for unit in view.battle.units:
		var node := view.node_of(unit.id)
		if node == null or not node.visible or unit.max_hp > 20 or unit.kind == "ball": continue
		if unit.kind == "puffball" and view.hover != unit.pos: continue
		var tall: float = {"mantis": 1.9, "cocoon": 1.32, "wasp": 1.25, "rhino": 1.15}.get(unit.kind, 0.85)
		var at := project(node.position + Vector3(0, tall, 0)) - Vector2(0, 14)
		var hp: int = view.shown_hp.get(unit.id, unit.hp)
		var after := hp
		if view.preview != null and not view.busy:
			var later := view.preview.unit_by_id(unit.id)
			if later != null: after = maxi(0, later.hp)
		var color := Ui.GOLD if unit.team == BugUnit.PLAYER else (Ui.PAPER if unit.kind == "cocoon" else Ui.RED)
		if view.battle.versus and (unit.owner >= 0 or unit.team < 2): color = Ui.SIDES[unit.owner if unit.owner >= 0 else unit.team]
		var w := 11.0
		var plate: int = unit.max_hp / 3 if unit.kind == "mantis" else 0
		if plate > 0: w = 15.0
		var total := unit.max_hp * (w + 2.0) + ((unit.max_hp / plate - 1) * 8.0 if plate > 0 else 0.0)
		var left := at.x - total * 0.5
		Ui.fill(self, Rect2(left - 5, at.y - 7, total + 8, 14), Color(Ui.INK, 0.86), 7)
		for i in unit.max_hp:
			var cell := Rect2(left + i * (w + 2.0) + (i / plate * 8.0 if plate > 0 else 0.0), at.y - 3, w, 6)
			var tint := Color(1, 1, 1, 0.13)
			if i < after: tint = color if i >= unit.gate else Color("8c8a84")
			elif i < hp: tint = Color(1, 1, 1, 0.45 + 0.55 * sin(time * 12.0))
			Ui.fill(self, cell, tint, 3)
		if not unit.intent.is_empty() and unit.intent.kind == "blast" and not view.busy:
			draw_circle(at + Vector2(0, -24), 16, Ui.RED, true, -1.0, true)
			Ui.icon(self, "blast", at + Vector2(0, -24), 11, Ui.INK)
		if unit.shield:
			Ui.icon(self, "brace", at + Vector2(total * 0.5 + 14, 1), 9, Ui.PAPER)
		if view.incoming.has(unit.id) and unit.team != BugUnit.ENEMY and not view.busy:
			# Lethal hits are solid red; survivable ones only outlined in it.
			var deadly: bool = view.incoming[unit.id] >= after
			# In words: a bare "−1" reads like something that already happened.
			var badge := Rect2(at + Vector2(-50, -46), Vector2(100, 32))
			Ui.fill(self, badge, Ui.RED if deadly else Ui.INK, 8, 0.0 if deadly else 2.0, Ui.RED)
			var ink := Ui.INK if deadly else Ui.PAPER
			Ui.text(self, badge.position + Vector2(12, 22), "hrozí", 19, ink, "bold")
			Ui.text(self, badge.position + Vector2(0, 25), "−%d" % view.incoming[unit.id], 27, ink, "head", HORIZONTAL_ALIGNMENT_RIGHT, 88)
	if view.selected != null and not view.busy and view.node_of(view.selected.id) != null:
		var node := view.node_of(view.selected.id)
		var at := project(node.position + Vector3(0, 1.55, 0)) + Vector2(0, -14 + sin(time * 4.0) * 5.0)
		if view.incoming.has(view.selected.id): at.y -= 34
		for one in [[24.0, Ui.INK], [17.0, Ui.SIDES[view.battle.side]]]:
			var r: float = one[0]
			draw_colored_polygon(PackedVector2Array([at + Vector2(-r, -r * 0.9), at + Vector2(r, -r * 0.9), at + Vector2(0, r * 0.75)]), one[1])

func draw_pops() -> void:
	for pop in pops:
		var t: float = pop.age
		var at := project(pop.at) + Vector2(pop.side, -70.0 * (1.0 - pow(1.0 - minf(t * 1.6, 1.0), 3.0)))
		var grow := 1.0 + 0.7 * exp(-t * 14.0)
		Ui.floating(self, at, pop.text, int(pop.size * grow), Color(pop.color, clampf((1.0 - t) * 3.0, 0, 1)))

# --- frame -------------------------------------------------------------------

func draw_status() -> void:
	var c := size.x * 0.5
	var battle := view.battle
	Ui.shade(self, Vector2(c, 0), Vector2(520, 170), 0.85)
	if battle.puzzle:
		Ui.text(self, Vector2(c - 400, 74), view.riddle.title, 40, Ui.PAPER, "head", HORIZONTAL_ALIGNMENT_CENTER, 800)
		Ui.text(self, Vector2(c - 400, 106), "Vyžeň všechny jedním tahem a uchraň kuklu", 21, Ui.PAPER, "body", HORIZONTAL_ALIGNMENT_CENTER, 800)
		return
	if battle.boss:
		Ui.text(self, Vector2(c - 300, 74), "Královna kudlanek", 40, Ui.PAPER, "head", HORIZONTAL_ALIGNMENT_CENTER, 600)
		Ui.text(self, Vector2(c - 300, 106), "Za tah praskne nejvýš jeden krunýř", 21, Ui.PAPER, "body", HORIZONTAL_ALIGNMENT_CENTER, 600)
	else:
		Ui.text(self, Vector2(c - 300, 74), ("Kolo %d z %d" if battle.versus else "Tah %d z %d") % [mini(battle.turn, battle.last_turn), battle.last_turn], 40, Ui.PAPER, "head", HORIZONTAL_ALIGNMENT_CENTER, 600)
		var step := 22.0 if battle.versus else 48.0
		var w := battle.last_turn * step - 6.0
		Ui.pips(self, Vector2(c - w * 0.5, 92), mini(battle.turn, battle.last_turn), battle.last_turn, Ui.PAPER, Color(Ui.PAPER, 0.28), step - 6.0, 5, 6)
	if battle.versus:
		for who in 2:
			var left := battle.nests(who).size()
			for i in 2:
				Ui.icon(self, "cocoon", Vector2(c + (-1 if who == 0 else 1) * (170 + i * 32), 62), 17, Color(Ui.SIDES[who], 1.0 if i < left else 0.22))
		return
	# Cocoons still standing, right next to how long they have to last.
	var alive := battle.cocoons().size()
	var total := alive + battle.lost_cocoons
	for i in total:
		Ui.icon(self, "cocoon", Vector2(c + (260 if battle.boss else 170) + i * 32, 62), 17, Ui.PAPER if i < alive else Color(Ui.PAPER, 0.22))

func draw_team() -> void:
	cards.clear()
	draw_side(BugUnit.PLAYER, 36.0)
	if view.battle.versus: draw_side(BugUnit.ENEMY, size.x - 366.0)

func draw_side(who: int, x: float) -> void:
	var tone: Color = Ui.SIDES[who]
	var playing := view.battle.side == who
	Ui.shade(self, Vector2(40 if who == 0 else size.x - 40, 150), Vector2(480, 330), 0.85)
	var y := 36.0
	for unit in view.battle.units:
		if unit.team != who: continue
		var rect := Rect2(x, y, 330, 82)
		cards.append([rect, unit])
		var on := unit == view.selected
		var fade := 0.35 if not unit.alive else (0.62 if (unit.acted and not on) else (0.8 if not playing else 1.0))
		if on:
			Ui.fill(self, Rect2(x, y - 1, 330, 80), Color(tone.lerp(Ui.INK, 0.72), 0.92), 14)
			Ui.fill(self, Rect2(x, y - 1, 330, 80), Color(tone, 0.0), 14, 2.0, tone)
		Ui.badge(self, unit.kind, rect.position + Vector2(54, 40), 33, who, fade)
		var name_width := Ui.wide(unit.title(), 30, "head")
		Ui.text(self, rect.position + Vector2(106, 40), unit.title(), 30, Color(tone if on or view.battle.versus else Ui.PAPER, fade), "head")
		var state := "vyřazen" if not unit.alive else ("otřesený" if unit.dazed else ("zaútočil" if unit.acted and playing else ""))
		Ui.text(self, rect.position + Vector2(118 + name_width, 40), state, 19, Ui.MUTED)
		Ui.pips(self, rect.position + Vector2(106, 54), view.shown_hp.get(unit.id, unit.hp), unit.max_hp, Color(tone if on else Ui.PAPER, fade), Color(Ui.PAPER, 0.24), 18, 6)
		y += 90

func draw_bar() -> void:
	var c := size.x * 0.5
	var y := size.y
	Ui.shade(self, Vector2(c, y), Vector2(780, 270), 0.8)
	Ui.shade(self, Vector2(size.x - 180, y), Vector2(460, 210), 0.6)
	var now: int = view.battle.ap
	var after: int = view.preview.ap if view.preview != null else now
	var right := c - 318.0
	var cost := planned_cost()
	if cost > 0 and cost <= now: after = now - cost
	Ui.text(self, Vector2(right - 200, y - 74), str(after), 104, Ui.RED if cost > now else (Ui.GOLD if after < now else Ui.PAPER), "title", HORIZONTAL_ALIGNMENT_RIGHT, 200)
	Ui.text(self, Vector2(right - 260, y - 42), "akčních bodů", 20, Ui.PAPER, "bold", HORIZONTAL_ALIGNMENT_RIGHT, 260)

	# The same number as a bar; what the action under the mouse would take blinks.
	var wide := (4 * 140.0 - 24.0 - 7 * 6.0) / 8.0
	var beat := 0.5 + 0.5 * cos(time * 7.0)
	for i in Defs.AP:
		var cell := Rect2(c - 268.0 + i * (wide + 6.0), y - 206, wide, 9)
		var tone := Ui.PAPER if i < now else Color(Ui.PAPER, 0.2)
		if cost > now and i < cost: tone = Color(Ui.RED, 0.35 + 0.65 * beat)
		elif i < now and i >= now - cost: tone = Color(Ui.GOLD, 0.2 + 0.8 * beat)
		Ui.fill(self, cell.grow(2.0), Color(Ui.INK, 0.6), 6)
		Ui.fill(self, cell, tone, 4)

## Action points that the thing under the mouse, or the chosen skill, would cost.
func planned_cost() -> int:
	if view.busy or view.selected == null or not view.my_turn(): return 0
	var list := skill_list()
	for index in chips.size():
		if chips[index].is_hovered() and index < list.size():
			return 0 if view.selected.acted else view.battle.skill_cost(view.selected, list[index])
	if view.skill != "": return view.battle.skill_cost(view.selected, view.skill)
	if view.routes.has(view.hover): return maxi(0, view.routes[view.hover].cost - view.selected.free_steps)
	return 0

func draw_info() -> void:
	var title := ""
	var lines: Array[String] = []
	var tint := Ui.PAPER
	var portrait := ""
	var list := skill_list()
	for index in chips.size():
		if chips[index].is_hovered() and index < list.size():
			var data: Dictionary = Defs.SKILLS[list[index]]
			title = data.name
			lines = [data.text]
			lines.append("Nabíjí se řetězením zásahů. Je zdarma a nespotřebuje útok." if data.get("ult", false) else "Cena %d AB · jeden útok za tah" % view.battle.skill_cost(view.selected, list[index]))
			tint = Ui.GOLD
	if title == "" and view.skill != "":
		title = Defs.SKILLS[view.skill].name
		lines = [Defs.SKILLS[view.skill].text]
		tint = Ui.GOLD
		if view.skill == "grab": lines.append("Vyber souseda." if view.victim == Vector2i(99, 99) else "Vyber, kam ho položit.")
		elif Defs.SKILLS[view.skill].target == "self": lines.append("Kliknutím nebo mezerníkem potvrď.")
		else: lines.append("Klikni na označené pole. Pravé tlačítko ruší.")
		var aimed := view.battle.at(view.hover) if view.battle.cells.has(view.hover) and view.victim == Vector2i(99, 99) else null
		var why := view.battle.refusal(view.selected, view.skill, aimed) if view.selected != null else ""
		if why != "": lines = [why]
	if title == "" and view.battle.cells.has(view.hover):
		var unit := view.battle.at(view.hover)
		var cell: Dictionary = view.battle.cells[view.hover]
		if unit != null:
			title = unit.title()
			portrait = unit.kind if unit.team != BugUnit.PROP else ""
			if Defs.ENEMIES.has(unit.kind):
				tint = Ui.RED
				lines = [Defs.ENEMIES[unit.kind].info]
				if unit.intent.is_empty() and not view.battle.puzzle: lines.append("Je otřesený a v tomto kole neútočí." if unit.dazed else "Na nikoho nedosáhne, v tomto kole neútočí.")
			elif Defs.HEROES.has(unit.kind):
				tint = Ui.SIDES[unit.team]
				lines = [Defs.HEROES[unit.kind].blurb]
				if unit.braced: lines.append("Je zapřený: nic s ním nehne.")
				if unit.dazed: lines.append("Je otřesený a v příštím tahu nezaútočí.")
				for part in unit.parts: lines.append("· %s: %s" % [Defs.PARTS[part].name, Defs.PARTS[part].text])
			elif unit.owner >= 0:
				tint = Ui.SIDES[unit.owner]
				title = "Kukla %s" % ["žlutých", "modrých"][unit.owner]
				lines = ["Kdo přijde o obě kukly, prohrál."]
				if unit.owner != view.battle.side: lines.append("Zraní ji skoro každý útok i brouk, který do ní narazí. Zvednout ani posunout nejde.")
				else: lines.append("Tahle je tvoje, braň ji.")
			else: lines = [Defs.PROPS[unit.kind].info]
		else:
			var parts: PackedStringArray = Defs.TERRAIN[cell.t].split(" · ")
			title = "Most z víčka" if cell.bridge else parts[0]
			if parts.size() > 1 and not cell.bridge: lines.append(parts[1][0].to_upper() + parts[1].substr(1) + ".")
			lines.append("Výška %d" % cell.h)
			if view.routes.has(view.hover) and view.skill == "": lines.append("Přesun za %d AB" % maxi(0, view.routes[view.hover].cost - view.selected.free_steps))
			for spawn in view.battle.spawns:
				if spawn.at == view.hover:
					title = "Tady se někdo hrabe ven"
					lines = ["Po tvém tahu: %s." % Defs.ENEMIES[spawn.kind].name, "Kdo na poli stojí, vylezení zastaví za 1 život."]
					tint = Ui.RED
		if unit != null and view.incoming.has(unit.id): lines.append("Po tvém tahu přijde o %d %s." % [view.incoming[unit.id], "život" if view.incoming[unit.id] == 1 else "životy" if view.incoming[unit.id] < 5 else "životů"])
		if cell.fire > 0: lines.append("Žhavé uhlíky: 1 poškození na konci kola. Uhasí je Vlna." if cell.fire > 50 else "Hoří: 1 poškození na konci kola.")
	if title == "": return
	var width := 372.0
	var height := 72.0
	for index in lines.size(): height += Ui.font().get_multiline_string_size(Ui.tie(lines[index]), HORIZONTAL_ALIGNMENT_LEFT, width - 48, 20).y + 8
	var rect := Rect2(size.x - width - 36, 330 if view.battle.versus else 36, width, height)
	Ui.plate(self, rect, Color(Ui.INK, 0.9), Color(Ui.PAPER, 0.2), 14)
	Ui.text(self, rect.position + Vector2(24, 46), title, 32, tint, "head")
	var y := rect.position.y + 78
	for index in lines.size():
		y += Ui.block(self, Vector2(rect.position.x + 24, y), lines[index], width - 48, 20, Ui.PAPER if index == 0 else Ui.MUTED) + 8

## Puzzle: the hint grows with every press, first who, then from where, then at whom.
func draw_clue() -> void:
	if not view.battle.puzzle or view.busy or coach >= 0: return
	var line := ""
	var blow := view.next_blow()
	if view.spent(): line = "Tudy cesta nevede. Zkus to znovu."
	elif view.clue > 0 and not blow.is_empty():
		var actor := view.battle.unit_by_id(blow[0])
		var name_of: String = Defs.SKILLS[blow[2]].name
		line = "Teď pomůže %s a jeho %s." % [actor.title(), name_of] if actor.kind != "ladybird" else "Teď pomůže Slunéčko a %s." % name_of
		if view.clue > 1: line = "%s: dojdi na modré pole a použij %s." % [actor.title(), name_of] if actor.pos != blow[1] else "%s už stojí dobře. Použij %s." % [actor.title(), name_of]
		if view.clue > 2:
			var prey := view.battle.at(blow[3])
			if prey != null and prey != actor: line += " Cíl: %s." % prey.title()
			elif Defs.SKILLS[blow[2]].target != "self": line += " Zkus různé směry, náhled ukáže výsledek."
	if line == "": return
	var width := 396.0
	var tall := Ui.font().get_multiline_string_size(Ui.tie(line), HORIZONTAL_ALIGNMENT_LEFT, width - 48, 22).y
	var rect := Rect2(size.x - width - 36, size.y - 140 - tall - 40, width, tall + 40)
	Ui.plate(self, rect, Ui.PAPER, Color(Ui.INK, 0.22), 14)
	Ui.block(self, rect.position + Vector2(24, 42), line, width - 48, 22, Ui.INK)

const LESSONS_PUZZLE := [
	["Dojdi a zaútoč", "Klikni na žlutě podbarvené pole a brouk tam dojde. Pak zmáčkni 1 nebo 2 a najeď na cíl: hra ukáže, kam odletí. Teprve pak klikni.", "attack"],
]
## [title, text, what the player does to move on]
const LESSONS := [
	["Pohyb", "Brouk ve světelném kruhu je na řadě. Klikni na žlutě podbarvené pole a dojde tam. Pole stojí 1 akční bod, do kopce 2. Body má celá trojice společné.", "move"],
	["Co přijde po tvém tahu", "Na červená pole nepřítel zaútočí, až ukončíš tah. „Hrozí −1“ znamená, že kukla nebo brouk přijde o 1 život. Najeď na nepřítele a dozvíš se, co umí.", "read"],
	["Útok", "Dojdi vedle nepřítele a zmáčkni 1 nebo 2. Bílý obrys ukazuje, na co dosáhneš. Najeď na cíl, uvidíš, kam odletí, a teprve pak klikni.", "attack"],
	["Terén je zbraň", "Do vody: utone. Na hřebík: o 2 poškození víc. Na kamaráda: bolí to oba. A když nepřítele jen posuneš, zasáhne místo kukly něco jiného.", "read"],
	["Třesk a konec tahu", "Každý zásah a náraz plní čtvrté tlačítko. Plné odpálí zvláštní útok zdarma. Až ti dojdou body nebo nápady, klikni na Konec tahu.", "turn"],
]
const LESSONS_DUEL := [
	["Pohyb", "Brouk ve světelném kruhu je na řadě. Klikni na podbarvené pole a dojde tam. Pole stojí 1 akční bod, do kopce 2. Jiného brouka vybereš kliknutím nebo klávesou Tab.", "move"],
	["Útok", "Dojdi vedle soupeře a zmáčkni 1 nebo 2. Bílý obrys ukazuje, na co dosáhneš. Najeď na cíl, uvidíš, co se stane, a teprve pak klikni. Každý brouk útočí jednou za tah.", "attack"],
	["Jak vyhrát", "Vyřaď všechny tři brouky, nebo znič obě kukly v soupeřově barvě. Kuklu zraní Odhoz, Stisk, Výpad i střelba. Zvednout ani posunout nejde.", "read"],
	["Obrana a konec tahu", "Zbyl ti bod? Zapři se (klávesa 3) a nic s tebou nehne. Pak klikni na Konec tahu a pusť k myši soupeře.", "turn"],
]
var lessons: Array = []
var lesson_turn := 0
var next_chip: Chip
var skip_chip: Chip
signal taught

func teach(list: Array) -> void:
	lessons = list
	coach = 0
	lesson_turn = view.battle.turn * 2 + view.battle.side
	next_chip = Chip.new("Další", Vector2.ZERO, Vector2(132, 54), "solid", true)
	next_chip.font_size = 26
	next_chip.pressed.connect(advance)
	skip_chip = Chip.new("Přeskočit návod", Vector2.ZERO, Vector2(170, 54), "link", true)
	skip_chip.font_size = 20
	skip_chip.size.x = Ui.wide(skip_chip.caption, 20, "bold") + 8.0
	skip_chip.pressed.connect(func(): coach = lessons.size() - 1; advance())
	add_child(next_chip)
	add_child(skip_chip)

func advance() -> void:
	coach += 1
	if coach < lessons.size(): return
	coach = -1
	next_chip.queue_free()
	skip_chip.queue_free()
	taught.emit()

## Doing the thing moves the lesson on; so does the button.
func watch_lesson() -> void:
	if coach < 0: return
	var here := not view.busy and not view.over and view.my_turn()
	var rect := coach_rect()
	next_chip.visible = here
	skip_chip.visible = here
	next_chip.caption = "Hotovo" if coach == lessons.size() - 1 else "Další"
	next_chip.position = rect.end - Vector2(156, 76)
	skip_chip.position = Vector2(rect.position.x + 24, rect.end.y - 76)
	if view.battle.turn * 2 + view.battle.side != lesson_turn:
		coach = lessons.size() - 1
		advance()
		return
	if not here: return
	match lessons[coach][2]:
		"move": if not view.history.is_empty(): advance()
		"attack": if view.battle.team(view.battle.side).any(func(u): return u.acted): advance()

func coach_rect() -> Rect2:
	var width := 396.0
	var tall := Ui.font().get_multiline_string_size(Ui.tie(lessons[coach][1]), HORIZONTAL_ALIGNMENT_LEFT, width - 48, 21).y
	var height := 100.0 + tall + 86.0
	return Rect2(size.x - width - 36, size.y - 140 - height, width, height)

func draw_coach() -> void:
	if coach < 0 or view.busy or not view.my_turn(): return
	var rect := coach_rect()
	Ui.plate(self, rect, Ui.PAPER, Color(Ui.INK, 0.22), 14)
	Ui.pips(self, rect.position + Vector2(24, 26), coach + 1, lessons.size(), Ui.INK, Ui.LINE, 28, 5)
	Ui.text(self, rect.position + Vector2(24, 72), lessons[coach][0], 34, Ui.INK, "head")
	Ui.block(self, rect.position + Vector2(24, 106), lessons[coach][1], rect.size.x - 48, 21, Ui.INK)

func draw_banner() -> void:
	if banner_time > 0.0:
		var t := 1.0 - banner_time / banner_length
		var open := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.72, 1.0, t))
		var y := size.y * 0.36
		Ui.shade(self, Vector2(size.x * 0.5, y - 34), Vector2(size.x * 0.52, 190), 0.85 * open)
		Ui.text(self, Vector2(0, y + (1.0 - smoothstep(0.0, 0.2, t)) * 18.0), banner_text, 120, Color(banner_color, open), "title", HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if chain_time > 0.0:
		var t := 1.5 - chain_time
		var grow := 1.0 + 0.5 * exp(-t * 12.0)
		var alpha := clampf(chain_time * 2.5, 0, 1)
		Ui.floating(self, Vector2(size.x * 0.5, size.y * 0.25), "Bang ×%d" % chain_count, int((64 + mini(chain_count, 8) * 9) * grow), Color(Ui.GOLD, alpha), "title")
