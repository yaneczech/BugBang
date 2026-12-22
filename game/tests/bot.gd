extends RefCounted
## The bot that plays the player's side of an expedition. `sloppy` is how careless it is.

static func value(b: Battle) -> float:
	if b.outcome == "win": return 1000.0
	if b.outcome == "lose": return -1000.0
	var score := 0.0
	var danger := {}
	for foe in b.team(BugUnit.ENEMY):
		score -= 5.0 + foe.hp * 2.5
		for cell in b.intent_cells(foe):
			var hit := b.at(cell)
			if hit != null and (foe.intent.kind not in ["shot", "roll"] or cell == b.intent_cells(foe)[-1]):
				danger[hit.id] = danger.get(hit.id, 0) + 1
	for unit in b.units:
		if not unit.alive: continue
		if unit.kind == "cocoon":
			score += 22.0 + unit.hp * 7.0 - danger.get(unit.id, 0) * 8.0
		elif unit.team == BugUnit.PLAYER:
			score += 12.0 + unit.hp * 4.0 - danger.get(unit.id, 0) * 5.0
			var near := 99
			for foe in b.team(BugUnit.ENEMY):
				near = mini(near, Hex.distance(foe.pos, unit.pos))
			score -= mini(near, 8) * 0.25
		elif unit.team == BugUnit.ENEMY:
			score += danger.get(unit.id, 0) * 3.0
	return score + b.ap * 0.35 + b.bang * 0.5

static func bot_turn(b: Battle, sloppy: float, rng: RandomNumberGenerator) -> Battle:
	for step in 12:
		var best: Battle = null
		var best_value := value(b) + 0.01
		for hero in b.team(BugUnit.PLAYER):
			var stands: Array = [hero.pos]
			var routes := b.reachable(hero, mini(b.move_budget(hero), 4))
			stands.append_array(routes.keys())
			for stand in stands:
				var base := b.clone()
				var me := base.unit_by_id(hero.id)
				if stand != hero.pos:
					base.do_move(me, stand)
					if not me.alive: continue
					var moved := value(base) + rng.randf() * sloppy
					if moved > best_value:
						best_value = moved
						best = base
				var skills: Array = Defs.HEROES[hero.kind].skills + [Defs.HEROES[hero.kind].ult, "brace"]
				for skill in skills:
					if not base.can_use(me, skill): continue
					for target in base.targets(me, skill):
						if Defs.SKILLS[skill].target == "cell" and base.at(target) == null and rng.randf() < 0.7:
							continue
						var drops: Array = base.grab_drops(me, target) if skill == "grab" else [Vector2i(99, 99)]
						for drop in drops:
							var trial := base.clone()
							trial.use_skill(trial.unit_by_id(hero.id), skill, target, drop)
							var v := value(trial) + rng.randf() * sloppy
							if v > best_value:
								best_value = v
								best = trial
		if best == null or b.outcome != "":
			break
		b = best
	return b
