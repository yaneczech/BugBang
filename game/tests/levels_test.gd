extends SceneTree
## Ice, coals, levels of an expedition and its saves.
## Godot --headless --path . -s res://game/tests/levels_test.gd
var bad := 0
var b: Battle
func expect(ok: bool, what: String) -> void:
	if not ok: bad += 1; print("FAIL  ", what)
func board(hero: String) -> BugUnit:
	b = Battle.new()
	for q in range(-6, 7):
		for r in range(-6, 7): b.cells[Vector2i(q, r)] = {"t": "dirt", "h": 0, "fire": 0, "bridge": false}
	b.versus = true; b.bang = Defs.BANG_MAX
	for who in 2:
		var egg := b.add_unit("cocoon", Vector2i(-6, 6 - who * 3)); egg.owner = who; egg.hp = 3; egg.max_hp = 3
	return b.add_unit(hero, Vector2i.ZERO)
func foe(cell: Vector2i, hp := 4) -> BugUnit:
	var u := b.add_unit("rhino", cell); u.team = BugUnit.ENEMY; u.hp = hp
	return u
func _init() -> void:
	OS.set_environment("BUGBANG_TEST", "1")
	# --- ice
	var hero := board("diver"); var a := foe(Vector2i(1, 0))
	b.use_skill(hero, "surge", a.pos); var plain := a.pos
	hero = board("diver"); a = foe(Vector2i(1, 0))
	for q in [3, 4]: b.cells[Vector2i(q, 0)].t = "ice"
	b.use_skill(hero, "surge", a.pos)
	expect(plain == Vector2i(3, 0) and a.pos == Vector2i(5, 0) and a.hp == 4, "ice carries to its far end (%s)" % a.pos)
	hero = board("diver"); a = foe(Vector2i(1, 0))
	for q in [3, 4]: b.cells[Vector2i(q, 0)].t = "ice"
	b.cells[Vector2i(5, 0)].t = "water"; b.use_skill(hero, "surge", a.pos); expect(not a.alive, "over ice into water")
	hero = board("diver"); for q in [1, 2]: b.cells[Vector2i(q, 0)].t = "ice"
	b.do_move(hero, Vector2i(1, 0)); expect(hero.pos == Vector2i(1, 0), "whoever walks holds on")
	b.ignite(Vector2i(2, 0)); expect(b.cells[Vector2i(2, 0)].fire == 0, "ice does not burn")
	# --- coals
	hero = board("diver"); a = foe(Vector2i(1, 0)); b.cells[a.pos].fire = Defs.COALS; b.cells[Vector2i(5, 5)].fire = Defs.COALS
	b.use_skill(hero, "surge", a.pos); expect(b.cells[Vector2i(1, 0)].fire == 0, "a wave puts coals out")
	a.pos = Vector2i(5, 5); b.ignite(a.pos); var lives := a.hp
	for i in 6: b.end_turn()
	expect(a.hp < lives and b.cells[Vector2i(5, 5)].fire > 50, "other coals keep burning and hurt")
	# --- every level and place
	for col in 6: for biome in Defs.BIOME_COLUMNS[col]: expect(Defs.BIOMES.any(func(x): return x.id == biome) and BoardTerrain.LOOKS.has(biome), "biome " + biome)
	var before := {}
	for hard in Defs.LEVELS.size():
		var force := 0
		for i in 12:
			var fight := LevelGen.build(Defs.BIOMES[i % Defs.BIOMES.size()].id, i % 5, "battle", 40 + i, hard)
			for unit in fight.team(BugUnit.ENEMY): force += unit.hp
			for unit in fight.units: expect(unit.team == BugUnit.PROP or fight.cells[unit.pos].fire == 0, "nobody starts on coals")
		expect(before.is_empty() or force > before.force, "level %d has more enemies than the one before" % hard)
		before = {"force": force}
		var queen: BugUnit = LevelGen.build("yard", 5, "boss", 77, hard).team(BugUnit.ENEMY).filter(func(u): return u.kind == "mantis")[0]
		expect(queen.hp == Defs.LEVELS[hard].plate * 3 and queen.gate == Defs.LEVELS[hard].plate * 2, "three plates of the queen")
	# --- saves
	var run := Run.start(["rhino", "stag", "dung"], 5, 3); run.save()
	expect(Run.resume() != null and Run.resume().hard == 3, "level is saved")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Run.SAVE)); data.erase("hard")
	FileAccess.open(Run.SAVE, FileAccess.WRITE).store_string(JSON.stringify(data))
	expect(Run.resume() != null and Run.resume().hard == 1, "a save from before the levels still loads")
	Run.forget()
	print("LEVELS PASS" if bad == 0 else "LEVELS FAILED %d" % bad)
	quit(bad)
