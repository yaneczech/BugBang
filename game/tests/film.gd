extends SceneTree
## Plays one attack at a time on a bare board and saves it as a strip of twelve frames.
## SHOTS=roll_ball,surge (ROUGH=1 for an uneven board) DIR=/out Godot --path . -s res://game/tests/film.gd
const HERO := {"roll_ball": "dung", "heap": "dung", "avalanche": "dung", "harpoon": "diver", "surge": "diver", "vortex": "diver", "balm": "ladybird", "goo": "ladybird", "swarm": "ladybird", "leap": "click", "snap": "click", "quake": "click"}
const O := Vector2i(-1, 0)
# skill: [target, cells of the foes, cells of the friends, seconds between frames]
const SCENES := {
	"roll_ball": [Vector2i(0, 0), [Vector2i(2, 0)], [], 0.10], "heap": [Vector2i(0, 0), [Vector2i(2, 0)], [], 0.06],
	"avalanche": [Vector2i(0, 0), [Vector2i(2, 0), Vector2i(1, -2), Vector2i(-1, 2)], [], 0.16],
	"harpoon": [Vector2i(2, 0), [Vector2i(2, 0)], [], 0.08], "surge": [Vector2i(0, 0), [Vector2i(0, 0), Vector2i(0, -1)], [], 0.09],
	"vortex": [O, [Vector2i(2, 0), Vector2i(1, -2), Vector2i(-1, 2)], [], 0.13], "balm": [Vector2i(0, 0), [], [Vector2i(0, 0)], 0.08],
	"goo": [Vector2i(2, 0), [Vector2i(2, 0)], [], 0.07], "swarm": [O, [], [Vector2i(1, 0), Vector2i(-1, 1)], 0.11],
	"leap": [Vector2i(1, 0), [Vector2i(2, 0), Vector2i(1, -1)], [], 0.09], "snap": [Vector2i(0, 0), [Vector2i(0, 0)], [], 0.10],
	"quake": [Vector2i(1, 0), [Vector2i(2, 0), Vector2i(1, -1), Vector2i(1, 1)], [], 0.10]}
var clock := 0.0
func _initialize() -> void:
	OS.set_environment("BUGBANG_TEST", "1")
	go.call_deferred()
func _process(delta: float) -> bool:
	clock += delta
	# A covered window draws nothing and its particles stand still; draw for it.
	if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false, delta)
	return false
func go() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, true)
	root.size = Vector2i(1600, 900)
	var app = load("res://game/main.tscn").instantiate()
	root.add_child(app)
	app.settings.coached_duel = true
	while app.scene == null: await process_frame
	await create_timer(0.8).timeout
	for skill in OS.get_environment("SHOTS").split(",", false) if OS.has_environment("SHOTS") else SCENES.keys():
		var scene: Array = SCENES[skill]
		var b := LevelGen.duel("yard", 7, [HERO[skill], "stag", "rhino"], ["rhino", "stag", "bombardier"])
		for cell in b.cells:
			if Hex.distance(cell, Vector2i.ZERO) <= 3: b.cells[cell].merge({"t": "dirt", "h": 0, "fire": 0}, true)
			if OS.has_environment("ROUGH") and Hex.distance(cell, Vector2i.ZERO) <= 3: b.cells[cell].h = [0, 1, 0, 0, 1][posmod(cell.x * 2 + cell.y, 5)]
		b.units = b.units.filter(func(u): return u.team != BugUnit.PROP or u.kind == "cocoon")
		var spots: Array = b.cells.keys().filter(func(c): return Hex.distance(c, Vector2i.ZERO) >= 4 and b.at(c) == null)
		for who in 2:
			var list := b.team(who)
			var wish: Array = [O] + scene[2] if who == 0 else scene[1]
			for i in list.size():
				list[i].pos = wish[i] if i < wish.size() else spots.pop_back()
				if who == 0: list[i].hp = maxi(1, list[i].hp - 2)
				elif skill != "roll_ball": list[i].dir = 3
		if skill in ["surge", "vortex"]: b.cells[O].t = "water"
		b.bang = Defs.BANG_MAX
		b.ap = Defs.AP
		app.show_duel({"battle": b, "biome": "yard", "seed": 5})
		await create_timer(3.6).timeout
		var view: BattleView = app.battle_view
		view.select(b.team(0)[0])
		view.tempo = 0.3
		view.choose_skill(skill)
		await create_timer(0.2).timeout
		view.stage.look_from(view.ground(Vector2i(0, 0)) + Vector3(0.6, 0.2, 0.5), 12.5, view.stage.pitch_target, view.stage.orbit_target, true)
		var ult: bool = Defs.SKILLS[skill].get("ult", false)
		view.hud.visible = false
		view.click(scene[0])
		clock = 0.0
		var strip := Image.create(1920, 1020, false, Image.FORMAT_RGB8)
		for i in 12:
			var due: float = (0.86 if ult else 0.12) + i * scene[3]
			while clock < due: await process_frame
			RenderingServer.force_draw(false)
			var frame := root.get_texture().get_image()
			var k := frame.get_width() / 1600.0
			frame = frame.get_region(Rect2i(Vector2i(int(200 * k), int(20 * k)), Vector2i(int(1200 * k), int(850 * k))))
			frame.resize(480, 340)
			frame.convert(Image.FORMAT_RGB8)
			strip.blit_rect(frame, Rect2i(0, 0, 480, 340), Vector2i(i % 4 * 480, i / 4 * 340))
		strip.save_jpg("%s/%s.jpg" % [OS.get_environment("DIR"), skill], 0.88)
		print("FILM ", skill)
		while view.busy: await process_frame
	quit()
