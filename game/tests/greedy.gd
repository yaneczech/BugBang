extends RefCounted
## A simple duel player for automated tests.
static func value(b: Battle, me: int) -> float:
	var score := 0.0
	for unit in b.units:
		if not unit.alive or (unit.team == BugUnit.PROP and unit.owner < 0): continue
		var mine: bool = (unit.owner if unit.owner >= 0 else unit.team) == me
		score += (unit.hp * 3.0 + 6.0) * (1.0 if mine else -1.0)
	if b.outcome != "": score += 500.0 if b.winner == me else -500.0
	return score
static func think(b: Battle) -> Dictionary:
	var me := b.side
	var best := {}
	var top := value(b, me) + 0.5
	for unit in b.team(me):
		for skill in Defs.HEROES[unit.kind].skills + [Defs.HEROES[unit.kind].ult]:
			if not b.can_use(unit, skill): continue
			for at in b.targets(unit, skill):
				for drop in (b.grab_drops(unit, at) if skill == "grab" else [Vector2i(99, 99)]):
					var c := {"t": "skill", "id": unit.id, "skill": skill, "at": at, "drop": drop}
					var trial := b.clone()
					trial.use_skill(trial.unit_by_id(unit.id), skill, at, drop)
					var worth := value(trial, me)
					if worth > top: top = worth; best = c
	if not best.is_empty() or b.ap < 3: return best
	# Nothing to hit: walk whoever still has an attack towards the nearest target.
	for unit in b.team(me):
		if unit.acted: continue
		var routes := b.reachable(unit, b.ap - 2)
		var goal := unit.pos; var near := gap(b, unit.pos, me)
		for cell in routes:
			if b.cells[cell].fire > 0 or b.cells[cell].t == "sap": continue
			if gap(b, cell, me) < near: near = gap(b, cell, me); goal = cell
		if goal != unit.pos: return {"t": "move", "id": unit.id, "to": goal}
	return {}
static func gap(b: Battle, from: Vector2i, me: int) -> int:
	var least := 99
	for unit in b.team(1 - me) + b.nests(1 - me): least = mini(least, Hex.distance(from, unit.pos))
	return least
