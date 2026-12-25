class_name Rival
extends RefCounted
## The computer as the second player of a duel. It only sees what a person sees
## and plays by the same commands; levels differ in how far it looks.

const NOWHERE := Vector2i(99, 99)
## Whoever fights from afar keeps this far.
const RANGE := {"bombardier": 3, "ladybird": 3, "diver": 3, "scout": 3, "click": 2}

## Commands to carry out next, in order; empty when it wants to end the turn.
static func think(b: Battle, level: int, rng: RandomNumberGenerator) -> Array:
	var data: Dictionary = Defs.RIVALS[level]
	var me := b.side
	var before := value(b, me, data.wary)
	var best: Array = []
	var top := -INF
	for unit in b.team(me):
		var skills: Array = Defs.HEROES[unit.kind].skills + [Defs.HEROES[unit.kind].ult]
		if skills.all(func(s): return not b.can_use(unit, s)): continue
		var stands: Array = [unit.pos]
		if data.walks: stands.append_array(stops(b, unit, b.move_budget(unit)).keys())
		for cell in stands:
			var base := b
			var me_there := unit
			if cell != unit.pos:
				base = b.clone()
				me_there = base.unit_by_id(unit.id)
				if not base.do_move(me_there, cell) or not me_there.alive or me_there.pos != cell: continue
			for skill in skills:
				if not base.can_use(me_there, skill): continue
				for at in base.targets(me_there, skill):
					if idle(base, me_there, skill, at): continue
					for drop in (base.grab_drops(me_there, at) if skill == "grab" else [NOWHERE]):
						if rng.randf() < data.blind: continue
						var trial := base.clone()
						trial.use_skill(trial.unit_by_id(unit.id), skill, at, drop)
						var worth: float = value(trial, me, data.wary) - (b.ap - trial.ap) * 0.35
						if Defs.SKILLS[skill].get("ult", false): worth -= 3.0      # worth saving for a better moment
						# A weaker player picks a worse attack, but never one that does nothing.
						if worth <= before + 0.6: continue
						worth += (rng.randf() - 0.5) * data.whim
						if worth <= top: continue
						top = worth
						best = [] if cell == unit.pos else [{"t": "move", "id": unit.id, "to": cell}]
						best.append({"t": "skill", "id": unit.id, "skill": skill, "at": at, "drop": drop})
	return best if not best.is_empty() else settle_down(b, level)

## Nothing to hit: come closer, or step out of reach, and dig in with what is left.
static func settle_down(b: Battle, level: int) -> Array:
	var data: Dictionary = Defs.RIVALS[level]
	var me := b.side
	for unit in b.team(me):
		var spare := 0 if unit.acted else 1
		if b.ap <= spare or unit.braced: continue
		var routes := stops(b, unit, b.move_budget(unit) - spare)
		var steps := b.trail(unit, (b.team(1 - me) + b.nests(1 - me)).map(func(u): return u.pos))
		var goal := unit.pos
		var top := post(b, unit, unit.pos, 0, data, steps) + 0.4
		for cell in routes:
			var worth := post(b, unit, cell, routes[cell].cost, data, steps)
			if worth > top: top = worth; goal = cell
		if goal != unit.pos: return [{"t": "move", "id": unit.id, "to": goal}]
	if data.wary > 0.0:
		for unit in b.team(me):
			if b.can_use(unit, "brace") and near(b, unit.pos, 1 - me) <= 4: return [{"t": "skill", "id": unit.id, "skill": "brace", "at": unit.pos, "drop": NOWHERE}]
	return []

## Places where a walk may end without harm.
static func stops(b: Battle, unit: BugUnit, budget: int) -> Dictionary:
	var routes := b.reachable(unit, budget)
	for cell in routes.keys():
		if b.cells[cell].fire > 0 or b.cells[cell].t in ["sap", "burrow"]: routes.erase(cell)
	return routes

## Skills aimed at nothing are not worth a try.
static func idle(b: Battle, unit: BugUnit, skill: String, at: Vector2i) -> bool:
	match Defs.SKILLS[skill].target:
		"cell", "jump":
			if skill != "leap" and skill != "quake" and b.at(at) != null: return false
			for dir in 6:
				var other := b.at(Hex.neighbor(at, dir))
				if other != null and other != unit and other.kind not in ["nail", "rock"]: return false
			return true
		"place": return true
		"self":
			if skill == "swarm": return false
			var least := near(b, unit.pos, 1 - b.side)
			if skill == "whirl":
				for nest in b.nests(1 - b.side): least = mini(least, Hex.distance(unit.pos, nest.pos))
			return least > (1 if skill == "whirl" else 3)
	return false

static func near(b: Battle, from: Vector2i, whose: int) -> int:
	var least := 99
	for unit in b.units:
		if unit.alive and unit.team == whose: least = mini(least, Hex.distance(from, unit.pos))
	return least

static func post(b: Battle, unit: BugUnit, cell: Vector2i, cost: int, data: Dictionary, steps: Dictionary) -> float:
	var me := unit.team
	var least := near(b, cell, 1 - me)
	for nest in b.nests(1 - me): least = mini(least, Hex.distance(cell, nest.pos))
	# Around obstacles, and no closer than its attacks need.
	var worth := -float(maxi(steps.get(cell, least + 6), RANGE.get(unit.kind, 1)))
	if data.wary > 0.0:
		worth -= peril(b, unit, cell) * data.wary
		worth += b.cells[cell].h * 0.15 - cost * 0.05
	return worth

## How much could go wrong for somebody standing here: water, nails and rims of the
## board next to it, and rivals close enough to make use of them.
static func peril(b: Battle, unit: BugUnit, cell: Vector2i) -> float:
	var close := 0
	for other in b.units:
		if other.alive and other.team == 1 - unit.team and Hex.distance(cell, other.pos) <= 5: close += 1
	if close == 0: return 0.0
	var risk := close * (0.35 if unit.hp > 2 else 0.9)
	if unit.fly or unit.braced: return risk
	for dir in 6:
		var next := Hex.neighbor(cell, dir)
		if not b.cells.has(next): continue
		if b.is_water(next) and not unit.floats(): risk += 0.9
		elif b.cells[next].fire > 0: risk += 0.3
		var other := b.at(next)
		if other != null and other.kind in ["nail", "puffball"]: risk += 0.35
	return risk

static func value(b: Battle, me: int, wary: float) -> float:
	if b.outcome != "": return 0.0 if b.winner == 2 else (900.0 if b.winner == me else -900.0)
	var score := (b.bang * 0.35 if b.side == me else 0.0)
	for who in 2:
		var sign := 1.0 if who == me else -1.0
		var team := b.team(who)
		var nests := b.nests(who)
		for unit in team:
			score += sign * (unit.hp * 3.0 + 7.0 + (6.0 if team.size() == 1 else 0.0) - (2.0 if unit.dazed else 0.0) - (1.0 if unit.rooted else 0.0) + (1.5 if unit.shield else 0.0))
			if b.cells[unit.pos].fire > 0 and not unit.fly and not unit.has("wax"): score -= sign * 2.0      # it will burn
			if wary > 0.0: score -= sign * peril(b, unit, unit.pos) * wary * (1.0 if who == me else 0.6)
		for nest in nests:
			score += sign * (nest.hp * 3.5 + 6.0 + (8.0 if nests.size() == 1 else 0.0))
	return score
