extends SceneTree
## The computer never attacks thin air, and finds its way around obstacles.
## Godot --headless --path . -s res://game/tests/ai_test.gd
var bad := 0
func expect(ok: bool, what: String) -> void:
	if not ok: bad += 1; print("FAIL  ", what)
func board(duel := false) -> Battle:
	var b := Battle.new()
	for q in range(-6, 7):
		for r in range(-6, 7): b.cells[Vector2i(q, r)] = {"t": "dirt", "h": 0, "fire": 0, "bridge": false}
	b.versus = duel
	for who in (2 if duel else 1):
		var egg := b.add_unit("cocoon", Vector2i(-6, 6 - who * 3))
		if duel: egg.owner = who
	return b
func seen(b: Battle, type: String) -> bool: return b.take_log().any(func(e): return e.type == type)
func _init() -> void:
	OS.set_environment("BUGBANG_TEST", "1")
	for level in Defs.LEVELS.size():
		for kind in ["tick", "ant", "soldier", "stinkbug", "pillbug", "wasp", "mantis"]:
			var b := board(); b.level = level; b.rng.seed = level + 5
			b.add_unit("rhino", Vector2i(-5, 0)); var foe := b.add_unit(kind, Vector2i(5, 1))
			EnemyAI.plan(b, foe)
			expect(foe.intent.is_empty() or b.intent_cells(foe).any(func(c): return b.at(c) != null and b.at(c).kind in ["rhino", "cocoon"]), "%s announces nothing in vain (level %d)" % [kind, level])
			expect(not foe.intent.is_empty() or mini(Hex.distance(foe.pos, Vector2i(-5, 0)), Hex.distance(foe.pos, Vector2i(-6, 6))) < 10, "%s comes closer (level %d)" % [kind, level])
		# --- the tick
		var b := board(); b.level = level
		var hero := b.add_unit("rhino", Vector2i.ZERO); var tick := b.add_unit("tick", Vector2i(2, 0))
		EnemyAI.plan(b, tick)
		expect(tick.intent.get("kind", "") == "blast" and Hex.distance(tick.pos, hero.pos) == 1, "a tick next to somebody is ready to blow (level %d)" % level)
		var other := b.clone()
		b.take_log(); b.strike(tick)
		expect(not tick.alive and hero.hp == hero.max_hp - 2 and seen(b, "explode"), "and it does")
		other.unit_by_id(hero.id).pos = Vector2i(-6, 0)
		var left := other.unit_by_id(tick.id); other.take_log(); other.strike(left)
		expect(left.alive and not seen(other, "explode"), "it waits when everybody has left")
		left.intent = {"kind": "blast", "dir": 0}
		var ant := other.add_unit("ant", Hex.neighbor(left.pos, 0)); other.strike(left)
		expect(not left.alive and not ant.alive, "shoved among its own it takes them along")
	# --- stunned is not the same as out of reach
	var s := board(); var stunned := s.add_unit("ant", Vector2i(1, 0)); stunned.intent = {"kind": "bite", "dir": 3}
	s.stun(stunned); expect(stunned.dazed and stunned.intent.is_empty(), "stunned")
	s.add_unit("rhino", Vector2i.ZERO); EnemyAI.plan(s, stunned); expect(not stunned.dazed, "only for one round")
	# --- around the water: a wall with one gap at the far end
	for duel in [false, true]:
		var b := board(duel)
		for r in range(-6, 6): b.cells[Vector2i(0, r)].t = "water"
		for egg in b.cocoons(): egg.pos = Vector2i(-6, 6 - egg.owner * 3) if duel else Vector2i(-6, -6)
		if duel: b.nests(1)[0].pos = Vector2i(-6, -6)
		b.add_unit("rhino", Vector2i(-2, -5)).team = BugUnit.ENEMY if duel else BugUnit.PLAYER
		var walker := b.add_unit("stag" if duel else "ant", Vector2i(2, -4))
		var rng := RandomNumberGenerator.new()
		for step in 14:
			if walker.pos.x < 0: break
			if duel:
				b.ap = Defs.AP; walker.acted = false
				for c in Rival.think(b, 1, rng):
					if c.t == "move": b.do_move(walker, c.to)
					else: b.use_skill(walker, c.skill, c.at, c.drop)
			else: b.level = 2; EnemyAI.plan(b, walker)
		expect(walker.pos.x < 0, "finds the way round the water (duel %s, ended at %s)" % [duel, walker.pos])
	# --- a duel: nobody in reach, no skill but bracing
	for level in Defs.RIVALS.size():
		for kind in Defs.HEROES:
			for tries in 6:
				var b := board(true); b.bang = Defs.BANG_MAX
				b.nests(1)[0].pos = Vector2i(-6, 5)
				b.add_unit("rhino", Vector2i(-6, 0)).team = BugUnit.ENEMY
				var me := b.add_unit(kind, Vector2i(6, 0)); var pal := b.add_unit("stag", Vector2i(5, 0))
				me.acted = false; pal.acted = true; b.ap = 3
				var rng := RandomNumberGenerator.new(); rng.seed = tries
				for c in Rival.think(b, level, rng):
					var health := b.strength(1)
					if c.t == "move": b.do_move(b.unit_by_id(c.id), c.to)
					else: b.use_skill(b.unit_by_id(c.id), c.skill, c.at, c.drop)
					# An avalanche can roll across the whole board and really hit.
					expect(c.t == "move" or c.skill in ["brace", "swarm"] or b.strength(1) < health, "%s does not use %s at nobody (level %d)" % [kind, c.get("skill", ""), level])
	print("AI PASS" if bad == 0 else "AI FAILED %d" % bad)
	quit(bad)
