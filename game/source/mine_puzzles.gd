extends SceneTree
## Draws small boards and keeps those that make a good riddle; one JSON line each.
## FLAT=1 with TIER=1 leaves Bang empty: more enemies, one blow.
## HERO=rhino TIER=0..2 START=0 SECONDS=50 Godot --headless --path . -s res://game/source/mine_puzzles.gd
const FOES := ["ant", "ant", "soldier", "stinkbug", "wasp", "tick", "pillbug"]
func _init() -> void:
	var hero := OS.get_environment("HERO")
	var tier := int(OS.get_environment("TIER"))
	var until := Time.get_ticks_msec() + int(OS.get_environment("SECONDS")) * 1000
	var number := int(OS.get_environment("START"))
	while Time.get_ticks_msec() < until:
		number += 1
		var b := draw(hero, tier, number)
		if b == null: continue
		b.ap = [8, 7, 6][tier]
		if tier > 0 and b.bang + tier != 1 and b.team(1).size() < 4 and not Solver.solve(b, 5000, 1, 0).plan.is_empty(): continue
		var s := Solver.solve(b, [5000, 30000, 40000][tier], 9, [99, 14, 24][tier])
		if s.ways.size() > s.enough: continue
		if s.plan.is_empty() or s.nodes > s.limit: continue
		var cheap: Array = s.ways.values().filter(func(v): return v <= s.best + 1)
		if cheap.size() > [6, 4, 10][tier]: continue
		if tier == 2 and (s.plan.size() < 2 or s.plan[0][0] == s.plan[1][0]): continue
		if tier == 1 and s.plan.size() < 2 and b.team(1).size() < 3: continue
		if s.plan[0][1] == b.team(0)[0].pos and tier < 2: continue
		var t := b.clone()
		var story := []
		for step in s.plan:
			var u := t.unit_by_id(step[0])
			if u.pos != step[1]: t.do_move(u, step[1])
			t.use_skill(u, step[2], step[3], step[4])
			for e in t.take_log(): if e.type not in ["walk", "damage", "bang", "skill"]: story.append(e.type + (":" + str(e.get("how", "")) if e.type == "die" else ""))
		print("P ", JSON.stringify({"n": number, "hero": hero, "tier": tier, "par": s.best, "ways": cheap.size(), "nodes": s.nodes, "plan": var_to_str(s.plan).replace("\n", ""),
			"foes": b.team(1).map(func(u): return u.kind), "story": story, "board": write(b)}))
	print("DREW ", number)
	quit()

static func write(b: Battle) -> Dictionary:
	return {"cells": b.cells.keys().map(func(c): return [c.x, c.y, b.cells[c].h, b.cells[c].t]),
		"units": b.units.map(func(u): return [u.kind, u.pos.x, u.pos.y]), "bang": b.bang}

func draw(hero: String, tier: int, number: int) -> Battle:
	var b := Battle.new()
	var rng := RandomNumberGenerator.new(); rng.seed = hash([hero, tier, number])
	var noise := FastNoiseLite.new(); noise.seed = number; noise.frequency = 0.2
	for q in range(-3, 4):
		for r in range(-3, 4):
			var c := Vector2i(q, r)
			if Hex.distance(c, Vector2i.ZERO) > 3 or (Hex.distance(c, Vector2i.ZERO) == 3 and rng.randf() < 0.2): continue
			var n := noise.get_noise_2d(q * 2.0 + r, r * 1.7)
			b.cells[c] = {"h": 2 if n > 0.22 else 1, "t": "dirt", "fire": 0, "bridge": false}
	var keys: Array = b.cells.keys()
	var pick := func(kind := "") -> Vector2i:
		for i in 60:
			var c: Vector2i = keys[rng.randi() % keys.size()]
			if b.at(c) == null and b.cells[c].t in ["dirt", "moss"]: return c
		return Vector2i(99, 99)
	if rng.randf() < 0.75:
		var c: Vector2i = pick.call()
		for i in rng.randi_range(2, 4):
			b.cells[c].t = "water"; b.cells[c].h = 0
			var near := range(6).map(func(d): return Hex.neighbor(c, d)).filter(func(x): return b.cells.has(x) and b.cells[x].t == "dirt")
			if near.is_empty(): break
			c = near[rng.randi() % near.size()]
	for i in rng.randi_range(0, 3): b.cells[pick.call()].t = "moss"
	if rng.randf() < 0.3:
		for i in 2: b.cells[pick.call()].t = "burrow"
	for kind in ["cocoon", "puffball", "puffball", "nail", "cap", "rock"]:
		if kind == "cocoon" or rng.randf() < 0.5: b.add_unit(kind, pick.call())
	b.add_unit(hero, pick.call())
	if tier == 2:
		var pool: Array = Defs.HEROES.keys().filter(func(k): return k != hero)
		b.add_unit(pool[rng.randi() % pool.size()], pick.call())
	if tier == 1 and OS.get_environment("FLAT") == "": b.bang = Defs.BANG_MAX
	for i in [2 if rng.randf() < 0.7 else 1, rng.randi_range(2, 4), rng.randi_range(2, 4)][tier]:
		b.add_unit(FOES[rng.randi() % FOES.size()], pick.call())
	if b.units.any(func(u): return not b.cells.has(u.pos)): return null
	return b
