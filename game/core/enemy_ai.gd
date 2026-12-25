class_name EnemyAI
## Picks a destination and a telegraphed attack. Enemies are deliberately
## a little reckless: they do not consider what the player may do to them.
## On the higher levels they agree on targets and mind where they stand.

static func plan(battle: Battle, unit: BugUnit) -> void:
	unit.intent = {}
	unit.dazed = false
	var data: Dictionary = Defs.ENEMIES[unit.kind]
	var temper: Dictionary = Defs.LEVELS[battle.level]
	var planned := promised(battle, unit) if temper.wit else {}
	var crossed := lines_of_fire(battle, unit)
	var steps := battle.trail(unit, prey(battle))
	var places := battle.reachable(unit, data.move + unit.rage)
	unit.rooted = false
	places[unit.pos] = {"cost": 0, "path": []}
	var home := unit.pos
	var best_score := -INF
	var best := {}
	for cell in places:
		var tile: Dictionary = battle.cells[cell]
		if cell != home and (tile.fire > 0 or tile.t == "burrow") and not unit.fly:
			continue
		if battle.spawns.any(func(s): return s.at == cell):
			continue
		unit.pos = cell
		var here: float = -places[cell].cost * 0.12
		if tile.fire > 0 and not unit.fly: here -= 4.0
		if crossed.has(cell): here -= 5.0
		if temper.wit: here -= exposed(battle, unit)
		# Without a worthwhile attack it comes closer and announces nothing.
		var options := [{"cell": cell, "dir": -1, "score": here - away(battle, cell, steps) * 0.6}]
		for dir in (1 if data.attack == "blast" else 6):
			unit.intent = {"kind": data.attack, "dir": dir}
			var worth := rate(battle, unit, planned)
			if worth > 0.0: options.append({"cell": cell, "dir": dir, "score": here + worth})
		for option in options:
			var score: float = option.score + battle.rng.randf() * temper.whim
			if score > best_score:
				best_score = score
				best = option
	unit.pos = home
	unit.intent = {}
	if best.is_empty():
		return
	if best.cell != home:
		battle.walk(unit, places[best.cell].path)
	if unit.alive and best.dir >= 0:
		unit.dir = best.dir
		unit.intent = {"kind": data.attack, "dir": best.dir}
		battle.emit("intent", {"id": unit.id, "dir": best.dir})
	reconsider(battle, unit)

## Somebody has just stepped into the aim of those who chose before: they aim anew
## from where they stand, or hold their fire.
static func reconsider(battle: Battle, newcomer: BugUnit) -> void:
	for other in battle.team(BugUnit.ENEMY):
		if other == newcomer or other.intent.is_empty() or rate(battle, other) > 0.0: continue
		var kind: String = other.intent.kind
		var best := {}
		var top := 0.0
		for dir in 6:
			other.intent = {"kind": kind, "dir": dir}
			var worth := rate(battle, other)
			if worth > top: top = worth; best = other.intent
		other.intent = best
		if not best.is_empty():
			other.dir = best.dir
			battle.emit("intent", {"id": other.id, "dir": best.dir})

## Everybody worth attacking.
static func prey(battle: Battle) -> Array:
	var result := []
	for other in battle.units:
		if other.alive and (other.team == BugUnit.PLAYER or other.kind == "cocoon"): result.append(other.pos)
	return result

## Steps to the nearest prey; behind an obstacle without a way round, as the crow flies.
static func away(battle: Battle, cell: Vector2i, steps: Dictionary) -> float:
	if steps.has(cell): return steps[cell]
	var nearest := 99
	for goal in prey(battle): nearest = mini(nearest, Hex.distance(cell, goal))
	return nearest + 6.0

## Cells where the others have already aimed. Walking in there would spoil it.
static func lines_of_fire(battle: Battle, but: BugUnit) -> Dictionary:
	var result := {}
	for other in battle.team(BugUnit.ENEMY):
		if other == but or other.intent.is_empty(): continue
		for cell in battle.intent_cells(other): result[cell] = true
	return result

## Damage the others have already announced: unit id -> lives.
static func promised(battle: Battle, but: BugUnit) -> Dictionary:
	var result := {}
	for other in battle.team(BugUnit.ENEMY):
		if other == but or other.intent.is_empty(): continue
		var hits := battle.intent_cells(other)
		if other.intent.kind in ["shot", "roll"] and not hits.is_empty(): hits = [hits[-1]]
		for cell in hits:
			var victim := battle.at(cell)
			if victim != null: result[victim.id] = result.get(victim.id, 0) + power(other)
	return result

static func power(unit: BugUnit) -> int:
	return 1 if Defs.ENEMIES[unit.kind].attack in ["bite", "shot"] else 2

## Standing next to water, a nail or a puffball invites a shove.
static func exposed(battle: Battle, unit: BugUnit) -> float:
	if unit.fly or unit.heavy: return 0.0
	var risk := 0.3 if battle.cells[unit.pos].t == "ice" else 0.0
	for dir in 6:
		var next := Hex.neighbor(unit.pos, dir)
		if not battle.cells.has(next): continue
		if battle.is_water(next): risk += 0.5
		var other := battle.at(next)
		if other != null and other.kind in ["nail", "puffball"]: risk += 0.3
	return minf(risk, 1.4)

## What an attack is worth; nothing at all unless it hits somebody.
static func rate(battle: Battle, unit: BugUnit, planned := {}) -> float:
	var score := 0.0
	var hits := battle.intent_cells(unit)
	if unit.intent.kind in ["shot", "roll"] and not hits.is_empty():
		if unit.intent.kind == "roll" and hits.any(func(c): return battle.is_water(c)):
			score -= 6.0
		hits = [hits[-1]]
	for cell in hits:
		var victim := battle.at(cell)
		if victim == null or victim == unit:
			continue
		if victim.kind == "cocoon":
			score += 5.0
			if Defs.LEVELS[battle.level].wit: score += finish(unit, victim, planned)
		elif victim.team == BugUnit.PLAYER:
			score += 4.4 + (1.2 if victim.hp <= 2 else 0.0)
			if Defs.LEVELS[battle.level].wit: score += finish(unit, victim, planned)
		elif victim.team == BugUnit.ENEMY:
			score -= 3.0
		elif victim.kind == "puffball":
			score -= 0.5
	return score

## Together they finish a target; nobody wastes a bite on one that is lost already.
static func finish(unit: BugUnit, victim: BugUnit, planned: Dictionary) -> float:
	var left: int = victim.hp - planned.get(victim.id, 0)
	if left <= 0: return -2.5
	return 2.0 if left <= power(unit) else 0.0
