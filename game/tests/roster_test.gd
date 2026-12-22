extends SceneTree
## What each of the newer beetles promises in its texts, on a bare board.
var bad := 0
var b: Battle
func expect(ok: bool, what: String) -> void:
	if not ok: bad += 1; print("FAIL  ", what)
func board(hero: String, at := Vector2i.ZERO) -> BugUnit:
	b = Battle.new()
	for q in range(-6, 7):
		for r in range(-6, 7): b.cells[Vector2i(q, r)] = {"t": "dirt", "h": 0, "fire": 0, "bridge": false}
	b.versus = true; b.bang = Defs.BANG_MAX
	for who in 2: nest(Vector2i(-6, 6 - who * 3), who)      # without cocoons a duel is over at once
	return b.add_unit(hero, at)
func foe(cell: Vector2i, hp := 4) -> BugUnit:
	var u := b.add_unit("rhino", cell); u.team = BugUnit.ENEMY; u.hp = hp
	return u
func nest(cell: Vector2i, whose: int, hp := 3) -> BugUnit:
	var u := b.add_unit("cocoon", cell); u.owner = whose; u.hp = hp; u.max_hp = 3
	return u
func _init() -> void:
	var hero := board("dung")
	var a := foe(Vector2i(4, 0))
	expect(b.use_skill(hero, "roll_ball", Vector2i(1, 0)) and a.hp == 2 and a.pos == Vector2i(5, 0), "ball hits from afar for 2 and shoves")
	expect(not b.units.any(func(u): return u.kind == "ball" and u.alive), "the ball crumbles")
	hero = board("dung"); b.cells[Vector2i(2, 0)].t = "water"
	b.use_skill(hero, "roll_ball", Vector2i(1, 0)); expect(not b.is_water(Vector2i(2, 0)), "a ball in water makes a bridge")
	hero = board("dung"); var own := nest(Vector2i(1, 0), 0)
	b.use_skill(hero, "roll_ball", Vector2i(1, 0)); expect(own.hp == 3, "own cocoon next to the beetle is spared")
	hero = board("dung"); var egg := nest(Vector2i(3, 0), 1)
	b.use_skill(hero, "roll_ball", Vector2i(1, 0)); expect(egg.hp == 1, "ball hurts a rival cocoon")
	hero = board("dung"); a = foe(Vector2i(4, 0)); expect(b.use_skill(hero, "heap", Vector2i(1, 0)) and b.at(Vector2i(1, 0)).kind == "ball", "heap leaves a ball")
	var ram := b.add_unit("rhino", Vector2i(0, 1)); ram.pos = Vector2i(0, 1); hero.pos = Vector2i(-3, 0); ram.pos = Vector2i.ZERO
	b.use_skill(ram, "horn", Vector2i(1, 0)); expect(a.hp == 2, "a shoved ball strikes for 2 (hp %d)" % a.hp)
	hero = board("dung"); var three := [foe(Vector2i(3, 0)), foe(Vector2i(0, 3)), foe(Vector2i(3, -3))]
	b.use_skill(hero, "avalanche", Vector2i(1, 0)); expect(three.all(func(u): return u.hp == 2), "avalanche rolls three ways")

	hero = board("diver"); b.cells[Vector2i(1, 0)].t = "water"
	expect(b.reachable(hero, 1).has(Vector2i(1, 0)), "diver may enter water"); b.do_move(hero, Vector2i(1, 0)); expect(hero.alive, "and does not drown")
	hero = board("diver"); a = foe(Vector2i(4, 0)); b.use_skill(hero, "harpoon", a.pos); expect(a.pos == Vector2i(1, 0) and a.hp == 3, "harpoon pulls to the side of the diver")
	hero = board("diver"); b.cells[Vector2i(2, 0)].t = "water"; a = foe(Vector2i(4, 0)); b.use_skill(hero, "harpoon", a.pos); expect(not a.alive, "pulled through water means drowned")
	hero = board("diver"); a = foe(Vector2i(1, 0)); b.cells[Vector2i(1, 0)].fire = 2
	b.use_skill(hero, "surge", a.pos); expect(a.pos == Vector2i(3, 0) and a.hp == 4 and b.cells[Vector2i(1, 0)].fire == 0, "wave shoves by 2 and puts fire out")
	hero = board("diver"); b.cells[Vector2i.ZERO].t = "water"; a = foe(Vector2i(1, 0)); b.use_skill(hero, "surge", a.pos); expect(a.hp == 3, "from water it also hurts")
	hero = board("diver"); a = foe(Vector2i(3, 0)); b.use_skill(hero, "vortex", hero.pos); expect(a.pos == Vector2i(1, 0) and a.hp == 3, "vortex draws in")

	hero = board("ladybird"); own = nest(Vector2i(1, 0), 0, 1); egg = nest(Vector2i(0, 1), 1, 1)
	expect(b.targets(hero, "balm") == [Vector2i(1, 0)], "heals its own cocoon, not the rival's"); b.use_skill(hero, "balm", own.pos); expect(own.hp == 3, "by 2")
	hero = board("ladybird"); a = foe(Vector2i(3, 0)); b.use_skill(hero, "goo", a.pos); expect(a.hp == 2 and a.rooted, "goo hurts and glues")
	b.end_turn(); expect(b.side == 1 and b.reachable(a, 8).is_empty(), "the glued one cannot walk in its turn"); b.end_turn(); expect(not a.rooted, "then it is free")
	hero = board("ladybird"); var pal := b.add_unit("stag", Vector2i(5, 5)); pal.hp = 2; b.use_skill(hero, "swarm", hero.pos); expect(pal.hp == 3 and pal.shield and hero.shield, "swarm heals and shields everybody")

	hero = board("click"); a = foe(Vector2i(3, 0)); b.cells[Vector2i(1, 0)].h = 3
	expect(b.use_skill(hero, "leap", Vector2i(2, 0)) and hero.pos == Vector2i(2, 0) and a.pos == Vector2i(4, 0) and a.hp == 4, "leap clears a wall and scatters")
	hero = board("click"); a = foe(Vector2i(1, 0)); foe(Vector2i(2, 0)); b.use_skill(hero, "snap", a.pos); expect(a.pos == Vector2i(4, 0) and a.hp == 3, "catapult throws over others by 3")
	hero = board("click"); a = foe(Vector2i(3, 0), 5); b.use_skill(hero, "quake", Vector2i(2, 0)); expect(a.hp == 3 and a.pos == Vector2i(5, 0), "quake: 2 damage, 2 cells")
	hero = board("click"); a = foe(Vector2i(3, 0), 1); b.take_log(); b.use_skill(hero, "quake", Vector2i(2, 0)); expect(b.log.filter(func(e): return e.type == "die")[0].blast == Battle.NO_BLAST, "an impact is no explosion")
	# Texts must fit what the player sees, and every beetle needs its icons and parts.
	for kind in Defs.HEROES:
		expect(ResourceLoader.exists("res://game/assets/models/%s.glb" % kind) and Defs.PARTS.values().filter(func(p): return p.get("for", "") == kind).size() == 2, "%s has a model and two parts" % kind)
	print("ROSTER PASS" if bad == 0 else "ROSTER FAILED %d" % bad)
	quit(bad)
