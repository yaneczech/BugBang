extends SceneTree
## One shot of the teaser, played by the real rules on a prepared board. See build.sh.
## SILENT=1 leaves the words out, for pictures on the web.
## SHOT=push Godot --path . --fixed-fps 60 --write-movie /out/push/f.png -s res://game/source/teaser/shots.gd

## Words over the picture, timed by frames of the recording.
class Words extends Control:
	var line := ""
	var letters := 0
	var height := 900.0
	var length := 0
	var start := -1
	var drop := false
	var first := false
	var card := false          # the last picture
	func age() -> int: return Engine.get_process_frames() - start if start >= 0 else -1
	func _process(_delta: float) -> void: queue_redraw()
	func put(at: Vector2, value: String, wish: int, color: Color, grow := 1.0, fade := 1.0, kind := "title") -> void:
		var wide := Ui.wide(value, wish, kind)
		draw_set_transform(at, 0.0, Vector2.ONE * grow)
		var from := Vector2(-wide * 0.5, wish * 0.34)
		for ring in [[wish * 0.28, 0.16], [wish * 0.18, 0.28], [wish * 0.09, 1.0]]:
			draw_string_outline(Ui.font(kind), from, value, HORIZONTAL_ALIGNMENT_LEFT, -1, wish, int(ring[0]), Color(Ui.INK, ring[1] * fade))
		draw_string(Ui.font(kind), from, value, HORIZONTAL_ALIGNMENT_LEFT, -1, wish, Color(color, fade))
		draw_set_transform(Vector2.ZERO)
	func _draw() -> void:
		var n := age()
		if OS.has_environment("SILENT") or n < 0: return
		if card:
			ending(n)
			return
		if n > length: return
		var left := length - n
		if line != "":
			if letters < 110: put(Vector2(960, 925), line, letters, Ui.PAPER, 1.0, clampf(minf((n - 14) / 16.0, left / 10.0), 0, 1))
			else:
				var x := minf(1.0, (n + 1) / 7.0)
				put(Vector2(960, height), line.to_upper(), letters, Ui.GOLD, 1.0 + 0.45 * (1 - x) * (1 - x), minf(x, left / 5.0))
		if first: draw_rect(Rect2(0, 0, 1920, 1080), Color(0, 0, 0, clampf(1.0 - n / 40.0, 0, 1)))
		if drop: draw_rect(Rect2(0, 0, 1920, 1080), Color(1, 1, 1, clampf(0.75 - n * 0.12, 0, 1)))
	func ending(n: int) -> void:
		Ui.shade(self, Vector2(160, 540), Vector2(1150, 900), 0.8)
		var x := minf(1.0, n / 13.0)
		var grow := 1.0 + 0.35 * (1 - x) * (1 - x)
		put(Vector2(346, 300), "BUG", 290, Ui.PAPER, grow, x)
		put(Vector2(418, 522), "BANG", 290, Ui.GOLD, grow, x)
		put(Vector2(418, 700), "Strč, chyť, odpal.", 64, Ui.PAPER, 1.0, clampf((n - 50) / 15.0, 0, 1), "head")
		put(Vector2(418, 780), "Zdarma pro Mac a Windows", 44, Ui.GOLD, 1.0, clampf((n - 80) / 15.0, 0, 1), "head")
		draw_rect(Rect2(0, 0, 1920, 1080), Color(1, 1, 1, clampf(1.0 - n / 8.0, 0, 1)))
		draw_rect(Rect2(0, 0, 1920, 1080), Color(0, 0, 0, clampf((n - length + 36) / 33.0, 0, 1)))

const AWAY := [Vector2i(-4, 3), Vector2i(4, -3), Vector2i(-4, 0), Vector2i(4, 0), Vector2i(0, 4), Vector2i(0, -4)]
var shot := OS.get_environment("SHOT")
var view: BattleView
var stage: Stage
var words := Words.new()
var spin := 0.0              # degrees per second
var push_in := 0.0           # metres per second towards the action
var bare := true

func _initialize() -> void:
	OS.set_environment("BUGBANG_TEST", "1")
	seed(7)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, true)
	RenderingServer.frame_pre_draw.connect(clean)
	process_frame.connect(tick)
	go.call_deferred()

func tick() -> void:
	if stage == null: return
	stage.orbit_target += spin / 60.0
	stage.distance_target -= push_in / 60.0

## A film shows no help lines, not even for a single frame.
func clean() -> void:
	if view == null or not bare or view.terrain == null: return
	view.terrain.fade_overlay(0.0)
	for one in [view.terrain.material, view.terrain.water]: one.set_shader_parameter("active_spot", Vector4.ZERO)
	for one in [view.halo, view.echo]: if one != null: one.layers = 0
	for pair in view.bases: if is_instance_valid(pair[0]): pair[0].layers = 0

func rest(sec: float) -> void:
	for i in int(sec * 60.0): await process_frame

## From here on the shot is in the film.
func cut() -> void:
	words.start = Engine.get_process_frames()
	print("MARK %d in" % words.start)

func go() -> void:
	root.add_child(Sfx.new())
	root.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/source/teaser/plan.json"))
	for one in plan.cuts:
		if one.shot != shot: continue
		words.line = one.text
		words.letters = int(one.size)
		words.length = roundi(one.beats * plan.beat * 60.0)
		words.drop = one.get("drop", false)
		words.first = one == plan.cuts[0]
	if shot == "title":
		words.card = true
		words.length = roundi(plan.end * 60.0)
	var layer := CanvasLayer.new()
	layer.layer = 90
	root.add_child(layer)
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(words)
	await call(shot)
	while words.age() < words.length + 30: await process_frame
	quit()

## mine and foes: [kind, cell]; the middle of the board is flat soil but for what `soil` says.
func board(biome: String, mine: Array, foes: Array, soil := {}, things := [], level_seed := 7) -> Battle:
	var duel: bool = foes.all(func(f): return Defs.HEROES.has(f[0]))
	var b := LevelGen.duel(biome, level_seed, ["rhino", "stag", "scout"], ["rhino", "stag", "scout"])
	b.versus = duel
	b.units = b.units.filter(func(u): return u.kind == "cocoon" and duel)
	for cell in b.cells:
		if Hex.distance(cell, Vector2i.ZERO) <= 3: b.cells[cell].merge({"t": "dirt", "h": 0, "fire": 0}, true)
	for cell in soil: b.cells[cell].merge(soil[cell], true)
	for entry in mine: b.add_unit(entry[0], entry[1]).team = BugUnit.PLAYER
	for entry in foes:
		var foe := b.add_unit(entry[0], entry[1])
		foe.team = BugUnit.ENEMY
		foe.dir = 3
	for entry in things: b.add_unit(entry[0], entry[1])
	for u in b.units: if u.kind == "cocoon": for i in 1: if Hex.distance(u.pos, Vector2i.ZERO) < 4: u.pos = AWAY[u.owner + 2]
	b.ap = 8
	b.bang = Defs.BANG_MAX
	b.take_log()
	view = BattleView.new()
	view.auto = true
	root.add_child(view)
	view.setup(b, biome, 5)
	view.tempo = 1.0
	stage = view.stage
	view.hud.get_parent().visible = false
	return b

func look(at: Vector3, far: float, tilt: float, turn: float) -> void: stage.look_from(at, far, tilt, turn, true)
func at(cell: Vector2i, up := 0.4) -> Vector3: return view.ground(cell) + Vector3(0, up, 0)
func hero(index := 0) -> BugUnit: return view.battle.team(0)[index]

func act(unit: BugUnit, skill: String, target: Vector2i, drop := Vector2i(99, 99)) -> void:
	view.select(unit)
	view.issue({"t": "skill", "id": unit.id, "skill": skill, "at": target, "drop": drop})
	if not view.busy: print("REFUSED ", shot, " ", skill)

# --- the shots -------------------------------------------------------------------------

func calm() -> void:
	board("yard", [["ladybird", Vector2i(0, 0)]], [["ant", AWAY[1]]], {Vector2i(0, 0): {"t": "moss"}, Vector2i(1, 0): {"t": "moss"}, Vector2i(0, -1): {"t": "moss"}})
	look(Vector3(0.5, 0.5, 0), 6.6, 13.0, 40.0)
	spin = -7.0; push_in = 0.35
	await rest(0.8); cut(); await rest(1.1); view.tempo = 0.6
	view.select(hero()); view.issue({"t": "move", "id": hero().id, "to": Vector2i(1, 0)})

func grid() -> void:
	board("yard", [["rhino", Vector2i(-1, 0)], ["bombardier", Vector2i(-1, 1)], ["scout", Vector2i(0, -1)], ["stag", Vector2i(-1, -1)]], [["ant", AWAY[1]]])
	look(Vector3(-0.8, 0.5, 0.1), 7.0, 13.0, 50.0)
	spin = 8.0; push_in = 0.6
	await rest(0.8); cut(); await rest(1.2)
	Sfx.play("equip", 0.0, 0.0)
	for u in view.battle.team(0): view.greet(u)
	await rest(0.7)
	for u in view.battle.team(0): view.node_of(u.id).cheer()

func push() -> void:
	board("pond", [["rhino", Vector2i(-1, 0)]], [["stag", Vector2i(0, 0)], ["scout", AWAY[1]]], {Vector2i(2, 0): {"t": "water", "h": -1}, Vector2i(3, 0): {"t": "water", "h": -1}, Vector2i(2, 1): {"t": "water", "h": -1}, Vector2i(3, -1): {"t": "water", "h": -1}, Vector2i(2, -1): {"t": "water", "h": -1}})
	look(Vector3(0.7, 0.4, 0), 9.2, 24.0, -14.0)
	spin = 5.0
	await rest(0.8); cut(); await rest(0.55); view.tempo = 0.5
	act(hero(), "horn", Vector2i(0, 0))

func catch() -> void:
	board("yard", [["stag", Vector2i(0, 0)]], [["rhino", Vector2i(1, 0)], ["scout", AWAY[1]]], {Vector2i(-1, 0): {"t": "sap"}, Vector2i(-2, 0): {"t": "sap"}, Vector2i(-1, 1): {"t": "sap"}})
	look(Vector3(0, 0.6, 0), 8.0, 20.0, 12.0)
	spin = -6.0
	await rest(0.8); cut(); await rest(0.45); view.tempo = 0.5
	act(hero(), "grab", Vector2i(1, 0), Vector2i(-1, 0))

func launch() -> void:
	board("sand", [["click", Vector2i(-1, 0)]], [["dung", Vector2i(0, 0)], ["scout", AWAY[1]]], {}, [["nail", Vector2i(1, 1)], ["puffball", Vector2i(1, 0)]])
	look(Vector3(2.0, 0.8, 0), 12.4, 19.0, -18.0)
	spin = 6.0
	await rest(0.8); cut(); await rest(0.3); view.tempo = 0.45
	act(hero(), "snap", Vector2i(0, 0))

func bang() -> void:
	var b := board("yard", [["bombardier", Vector2i(-3, 1)]], [["ant", Vector2i(0, 0)], ["tick", Vector2i(1, 0)], ["stinkbug", Vector2i(0, -1)], ["ant", Vector2i(0, 1)], ["soldier", Vector2i(1, -1)], ["ant", AWAY[1]]], {}, [["puffball", Vector2i(-1, 1)]])
	for u in b.team(1): if u.hp > 1 and u.pos != AWAY[1]: u.hp = 1
	look(Vector3(-0.3, 0.4, 0), 11.0, 27.0, -10.0)
	spin = 5.0; push_in = 0.5
	await rest(0.8); cut()
	act(hero(), "bigbang", Vector2i(0, 0))

func bowling() -> void:
	board("sand", [["dung", Vector2i(-2, 0)]], [["ant", Vector2i(1, 0)], ["soldier", Vector2i(0, -2)], ["ant", Vector2i(-2, 2)], ["stinkbug", AWAY[1]]])
	look(Vector3(-0.8, 0.4, 0), 11.0, 27.0, 14.0)
	spin = -7.0
	await rest(0.6); act(hero(), "avalanche", Vector2i(-1, 0)); await rest(0.45); cut()

func quake() -> void:
	board("stump", [["click", Vector2i(-3, 0)]], [["ant", Vector2i(2, 0)], ["pillbug", Vector2i(1, -1)], ["stinkbug", Vector2i(1, 1)], ["ant", AWAY[1]]])
	look(Vector3(0.6, 0.5, 0), 11.0, 24.0, -16.0)
	spin = 7.0
	await rest(0.6); act(hero(), "quake", Vector2i(1, 0)); await rest(0.6); cut()

## The game as it is played, with everything a player sees.
func table() -> void:
	bare = false
	words.height = 715.0      # above the buttons
	var portraits := Portraits.new()
	root.add_child(portraits)
	await portraits.build()
	var b := board("yard", [["rhino", Vector2i(-1, 0)], ["bombardier", Vector2i(-2, 2)], ["scout", Vector2i(-2, -1)]], [["ant", Vector2i(0, 0)], ["stinkbug", Vector2i(1, 1)], ["soldier", Vector2i(2, -2)]],
		{Vector2i(2, 0): {"t": "water", "h": -1}, Vector2i(3, -1): {"t": "water", "h": -1}, Vector2i(2, 1): {"t": "water", "h": -1}, Vector2i(3, 0): {"t": "water", "h": -1}, Vector2i(-1, 3): {"h": 1}, Vector2i(-2, 3): {"h": 1}, Vector2i(1, -3): {"t": "moss", "h": 1}, Vector2i(2, -3): {"t": "moss", "h": 1}, Vector2i(-3, 0): {"t": "moss"}},
		[["cocoon", Vector2i(-3, 1)], ["cocoon", Vector2i(-1, -2)], ["puffball", Vector2i(0, 2)], ["nail", Vector2i(0, -2)], ["cap", Vector2i(-3, 3)]])
	b.bang = 5
	b.last_turn = Defs.TURNS
	b.unit_by_id(b.team(1)[0].id).intent = {"kind": "bite", "dir": 3, "at": Vector2i(-1, 0)}
	view.refresh()
	view.hud.get_parent().visible = true
	view.go_home()
	view.hud.banner_time = 0.0
	view.select(hero())
	await rest(2.6); cut(); await rest(0.35)
	view.choose_skill("horn")
	await rest(0.4)
	view.show_preview(Vector2i(0, 0))
	await rest(1.35)
	view.click(Vector2i(0, 0))

func scenery(biome: String, turn: float) -> void:
	view = BattleView.new()
	view.auto = true
	root.add_child(view)
	view.setup(LevelGen.duel(biome, 21, ["rhino", "diver", "ladybird"], ["dung", "click", "stag"]), biome, 5)
	view.hud.get_parent().visible = false
	stage = view.stage
	look(Vector3(0, 0, 0.3), 19.0, 34.0, turn)
	spin = 14.0; push_in = 1.6
	await rest(0.8); cut()

func pond() -> void: await scenery("pond", -20.0)
func sand() -> void: await scenery("sand", -30.0)
func frost() -> void: await scenery("frost", -38.0)
func embers() -> void: await scenery("embers", -8.0)

func boss() -> void:
	board("embers", [["rhino", Vector2i(-1, 0)], ["scout", Vector2i(-2, 1)], ["ladybird", Vector2i(-1, -1)]], [["mantis", Vector2i(1, 0)]])
	look(Vector3(0.7, 0.8, 0), 8.6, 10.0, -32.0)
	spin = 6.0; push_in = 0.8
	await rest(0.8); cut(); await rest(1.1)
	var foe := view.battle.team(1)[0]
	view.node_of(foe.id).cheer()
	stage.shake(0.6)
	Sfx.play("slash", 0.0, 2.0, 0.7)
	await rest(0.9)
	view.node_of(foe.id).strike("jaws")
	Sfx.play("crunch", 0.0, 2.0, 0.7)
	stage.shake(0.7)

func title() -> void:
	bare = false
	var menu := MenuScreen.new()
	root.add_child(menu)
	for layer in menu.get_children().filter(func(n): return n is CanvasLayer): layer.visible = false
	await rest(1.2); cut()
