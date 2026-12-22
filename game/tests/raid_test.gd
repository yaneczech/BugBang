extends SceneTree
## Every beetle can hurt a rival's cocoon in a duel, never its own, and never in the campaign.
var bad := 0
func expect(ok: bool, what: String) -> void:
	if not ok: bad += 1; print("FAIL  ", what)
func _init() -> void:
	for skill in [["rhino", "horn", 1], ["stag", "crush", 2], ["rhino", "bulldoze", 2]]:
		for mine in [false, true]:
			var b := LevelGen.duel("yard", 7, ["rhino", "stag", "bombardier"], ["rhino", "stag", "scout"])
			var egg: BugUnit = b.nests(0 if mine else 1)[0]
			var hero: BugUnit = b.team(0).filter(func(u): return u.kind == skill[0])[0]
			for d in 6:
				var c := Hex.neighbor(egg.pos, d)
				if b.cells.has(c) and b.at(c) in [null, hero] and not b.is_water(c): hero.pos = c; break
			expect(Hex.distance(hero.pos, egg.pos) == 1, "setup")
			b.bang = Defs.BANG_MAX
			var before := egg.hp
			var done := b.use_skill(hero, skill[1], egg.pos)
			if mine: expect(egg.hp == before, "%s spares its own cocoon" % skill[1])
			else: expect(done and before - egg.hp == skill[2], "%s hurts the cocoon by %d (did %d)" % [skill[1], skill[2], before - egg.hp])
			expect(b.refusal(hero, "flip", egg) != "", "flip explains itself")
	var c := LevelGen.build("yard", 0, "battle", 5)
	for egg in c.cocoons(): expect(not c.raidable(egg), "campaign cocoons are safe")
	print("RAID PASS" if bad == 0 else "RAID FAILED")
	quit(bad)
