extends SceneTree
## Rules, invariants and a greedy bot that plays whole battles.
## Godot --headless --path . -s res://game/tests/rules_test.gd

const Bot := preload("res://game/tests/bot.gd")
var failures := 0
var finished_sections := 0

func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL  ", message)

func flat(width := 5) -> Battle:
	var b := Battle.new()
	for q in range(-width, width + 1):
		for r in range(-3, 4):
			b.cells[Vector2i(q, r)] = {"h": 1, "t": "dirt", "fire": 0, "bridge": false}
	b.add_unit("cocoon", Vector2i(-width, 3))
	b.waves = [["ant"]]
	return b

func _initialize() -> void:
	OS.set_environment("BUGBANG_TEST", "1")
	physics()
	save_roundtrip()
	simulate()
	expect(finished_sections == 3, "a script error interrupted the tests")
	print("PASS" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures else 0)

func physics() -> void:
	var b := flat()
	var rhino := b.add_unit("rhino", Vector2i(0, 0))
	var ant := b.add_unit("ant", Vector2i(1, 0))
	expect(b.use_skill(rhino, "horn", ant.pos), "horn is usable")
	expect(ant.pos == Vector2i(3, 0) and ant.hp == 1, "horn pushes two cells")
	expect(b.ap == Defs.AP - 2 and not b.use_skill(rhino, "horn", Vector2i(1, 0)), "one attack per turn")

	b = flat()
	rhino = b.add_unit("rhino", Vector2i(0, 0))
	ant = b.add_unit("ant", Vector2i(1, 0))
	b.add_unit("nail", Vector2i(2, 0))
	b.use_skill(rhino, "horn", ant.pos)
	expect(not ant.alive, "the nail finishes a shoved ant")

	b = flat()
	b.cells[Vector2i(2, 0)].t = "water"
	rhino = b.add_unit("rhino", Vector2i(0, 0))
	ant = b.add_unit("soldier", Vector2i(1, 0))
	b.use_skill(rhino, "horn", ant.pos)
	expect(not ant.alive, "ground bugs drown")
	var wasp := b.add_unit("wasp", Vector2i(1, 0))
	rhino.acted = false
	b.use_skill(rhino, "horn", wasp.pos)
	expect(wasp.alive and wasp.pos == Vector2i(3, 0), "wasps fly over water")

	b = flat()
	b.cells[Vector2i(3, 0)].t = "water"
	rhino = b.add_unit("rhino", Vector2i(0, 0))
	b.add_unit("cap", Vector2i(1, 0))
	b.use_skill(rhino, "horn", Vector2i(1, 0))
	expect(b.cells[Vector2i(3, 0)].bridge, "the cap bridges water")

	b = flat()
	rhino = b.add_unit("rhino", Vector2i(-1, 0))
	ant = b.add_unit("ant", Vector2i(0, 0))
	b.add_unit("puffball", Vector2i(2, 0))
	b.add_unit("puffball", Vector2i(3, 0))
	b.use_skill(rhino, "horn", ant.pos)
	expect(b.team(BugUnit.PROP).size() == 1, "puffballs chain")
	expect(b.bang > 0 and b.best_chain >= 3, "chains feed the Bang meter")

	b = flat()
	b.cells[Vector2i(1, 0)].t = "burrow"
	b.cells[Vector2i(-3, 0)].t = "burrow"
	rhino = b.add_unit("rhino", Vector2i(-1, 0))
	ant = b.add_unit("ant", Vector2i(0, 0))
	b.use_skill(rhino, "horn", ant.pos)
	expect(ant.pos == Vector2i(-3, 0), "a burrow spits the victim out elsewhere")

	b = flat()
	var stag := b.add_unit("stag", Vector2i(0, 0))
	ant = b.add_unit("soldier", Vector2i(1, 0))
	ant.intent = {"kind": "slam", "dir": 3}
	expect(b.use_skill(stag, "grab", ant.pos, Vector2i(0, 1)), "grab works")
	expect(ant.pos == Vector2i(0, 1) and b.intent_cells(ant) == [Vector2i(-1, 1)], "a moved attack hits elsewhere")

	b = flat()
	rhino = b.add_unit("rhino", Vector2i(0, 0))
	b.use_skill(rhino, "brace", rhino.pos)
	b.push(rhino, 0, 2)
	b.hurt(rhino, 1)
	expect(rhino.pos == Vector2i(0, 0) and rhino.hp == 6, "brace holds")

	b = flat()
	b.cells[Vector2i(2, 0)].h = 3
	rhino = b.add_unit("rhino", Vector2i(1, 0))
	expect(not b.reachable(rhino, 1).has(Vector2i(2, 0)), "a two-level wall cannot be climbed directly")
	var before := JSON.stringify(b.cells)
	var copy := b.clone()
	copy.ignite(Vector2i(0, 0))
	expect(JSON.stringify(b.cells) == before, "previews never touch the real battle")
	var duel := Battle.new()
	for q in range(-4, 5):
		for r in range(-2, 3): duel.cells[Vector2i(q, r)] = {"h": 1, "t": "dirt", "fire": 0, "bridge": false}
	duel.boss = true
	duel.last_turn = 99
	duel.add_unit("cocoon", Vector2i(-4, 0)); duel.add_unit("rhino", Vector2i(-4, 2))
	var queen := duel.add_unit("mantis", Vector2i(4, -2))
	duel.hurt(queen, 50)
	expect(queen.hp == 8, "one turn breaks at most one plate")
	duel.end_turn()
	expect(queen.gate == 4 and queen.rage == 1, "a broken plate makes the boss angrier")
	duel.cells[queen.pos].t = "water"
	duel.settle(queen, true)
	expect(queen.alive and queen.hp == 5, "water only wounds the boss")
	finished_sections += 1

func save_roundtrip() -> void:
	var had := FileAccess.get_file_as_string(Run.SAVE) if FileAccess.file_exists(Run.SAVE) else ""
	var run := Run.start(["rhino", "stag", "scout"], 77)
	run.current = 0
	run.equip("plate", "stag")
	run.save()
	var loaded := Run.resume()
	expect(loaded != null and loaded.hero("stag").max == 7 and loaded.options() == run.options(), "a run survives saving")
	if had != "":
		FileAccess.open(Run.SAVE, FileAccess.WRITE).store_string(had)
	else:
		Run.forget()
	finished_sections += 1

# --- greedy bot ------------------------------------------------------------

func check_invariants(b: Battle) -> void:
	var seen := {}
	for unit in b.units:
		if not unit.alive: continue
		expect(b.cells.has(unit.pos), "%s stays on the board" % unit.kind)
		expect(not seen.has(unit.pos), "%s shares a cell" % unit.kind)
		seen[unit.pos] = true
	expect(b.ap >= 0, "AP never goes negative")

func simulate() -> void:
	var games := int(OS.get_environment("GAMES")) if OS.has_environment("GAMES") else 3
	var sloppy := float(OS.get_environment("SLOPPY")) if OS.has_environment("SLOPPY") else 6.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5 + int(OS.get_environment("START"))
	var teams := [["rhino", "stag", "bombardier"], ["rhino", "bombardier", "scout"], ["stag", "bombardier", "scout"], ["rhino", "stag", "scout"],
		["dung", "diver", "ladybird"], ["click", "dung", "rhino"], ["diver", "ladybird", "click"], ["stag", "ladybird", "dung"]]
	var start := int(OS.get_environment("START"))
	var table := {}
	for game in range(start, start + games):
		var run := Run.start(teams[game % teams.size()], 1000 + game * 13)
		while run.finished == "":
			var options := run.options()
			run.current = options[rng.randi_range(0, options.size() - 1)]
			var node: Dictionary = run.nodes[run.current]
			var key := "%d %s" % [node.col, node.type]
			if node.type == "workshop":
				for hero in run.heroes: hero.hp = mini(hero.max, hero.hp + 3)
			else:
				var b := run.make_battle()
				check_invariants(b)
				while b.outcome == "" and b.turn < 20:
					b = Bot.bot_turn(b, sloppy, rng)
					check_invariants(b)
					b.end_turn()
					check_invariants(b)
				var row: Array = table.get(key, [0, 0, 0, 0, 0])
				row[0] += 1
				row[1] += 1 if b.outcome == "win" else 0
				row[2] += b.cocoons().size()
				row[3] += b.turn
				row[4] += b.best_chain
				table[key] = row
				run.settle_battle(b)
			if run.finished == "":
				var offer := run.offers(3, 1)
				if not offer.is_empty():
					for hero in run.heroes:
						if run.fits(offer[0], hero.kind):
							run.equip(offer[0], hero.kind)
							break
		print("run %d %s: %s at column %d, kills %d, best chain %d" % [game, teams[game % teams.size()], run.finished, run.level(), run.stats.kills, run.stats.chain])
	for key in table:
		var row: Array = table[key]
		print("%-12s battles %d  won %d  cocoons %.1f  turns %.1f  chain %.1f" % [key, row[0], row[1], row[2] / float(row[0]), row[3] / float(row[0]), row[4] / float(row[0])])
	finished_sections += 1
