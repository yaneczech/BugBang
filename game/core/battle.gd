class_name Battle
extends RefCounted
## Complete, presentation-free rules. Every change is appended to `log` as an
## event dictionary, which the view replays. A cloned battle is used for previews.

var cells := {}          # Vector2i -> {"h": int, "t": String, "fire": int, "bridge": bool}
var units: Array[BugUnit] = []
var log: Array[Dictionary] = []
var ap := Defs.AP
var turn := 1
var last_turn := Defs.TURNS
var bang := 0
var chain := 0
var best_chain := 0
var style := 0
var lost_cocoons := 0
var kills := 0
var outcome := ""        # "", "win", "lose"
var spawns: Array[Dictionary] = []   # {"at": Vector2i, "kind": String}
var waves: Array = []                # kinds that emerge after each turn
var boss := false
var puzzle := false     # one turn to drive everybody off, the enemies only stand there
var level := 1           # index to Defs.LEVELS
## Duel: two players take turns with the same rules. `side` is whoever acts now;
## in a campaign battle it stays PLAYER for good.
var versus := false
var side := BugUnit.PLAYER
var bank := [0, 0]       # Bang of both players; `bang` is always the active one's
var winner := -1         # duel: 0, 1, or 2 for a draw
var rng := RandomNumberGenerator.new()
var next_id := 1
var depth := 0

func clone() -> Battle:
	var b := Battle.new()
	for cell in cells:
		b.cells[cell] = cells[cell].duplicate()
	for unit in units:
		b.units.append(unit.clone())
	b.ap = ap; b.turn = turn; b.last_turn = last_turn; b.bang = bang
	b.best_chain = best_chain; b.style = style; b.lost_cocoons = lost_cocoons; b.kills = kills
	b.outcome = outcome; b.boss = boss; b.puzzle = puzzle; b.level = level; b.next_id = next_id
	b.versus = versus; b.side = side; b.bank = bank.duplicate(); b.winner = winner
	b.spawns = spawns.duplicate(true)
	b.waves = waves.duplicate(true)
	b.rng.seed = rng.seed
	b.rng.state = rng.state
	return b

const NO_BLAST := Vector2i(99, 99)
var blast := NO_BLAST      # centre of the explosion that is hurting right now; for the view only

## Damage done by the explosion itself, not by what it throws around.
func scorch(unit: BugUnit, amount: int, center: Vector2i, source: BugUnit = null) -> void:
	var outer := blast
	blast = center
	hurt(unit, amount, source)
	blast = outer

func emit(type: String, data := {}) -> void:
	data["type"] = type
	log.append(data)

func take_log() -> Array[Dictionary]:
	var result := log
	log = []
	return result

# --- queries ---------------------------------------------------------------

func unit_by_id(id: int) -> BugUnit:
	for unit in units:
		if unit.id == id:
			return unit
	return null

func at(cell: Vector2i) -> BugUnit:
	for unit in units:
		if unit.alive and unit.pos == cell:
			return unit
	return null

func team(which: int) -> Array[BugUnit]:
	var result: Array[BugUnit] = []
	for unit in units:
		if unit.alive and unit.team == which:
			result.append(unit)
	return result

func foe() -> int:
	return BugUnit.ENEMY if side == BugUnit.PLAYER else BugUnit.PLAYER

func nests(which: int) -> Array[BugUnit]:
	return cocoons().filter(func(u): return u.owner == which)

func cocoons() -> Array[BugUnit]:
	var result: Array[BugUnit] = []
	for unit in units:
		if unit.alive and unit.kind == "cocoon":
			result.append(unit)
	return result

func is_water(cell: Vector2i) -> bool:
	return cells[cell].t == "water" and not cells[cell].bridge

func burrow_exit(cell: Vector2i) -> Vector2i:
	var list: Array[Vector2i] = []
	for other in cells:
		if cells[other].t == "burrow":
			list.append(other)
	if list.size() < 2:
		return cell
	return list[(list.find(cell) + 1) % list.size()]

func step_cost(unit: BugUnit, from: Vector2i, to: Vector2i) -> int:
	if not cells.has(to):
		return 99
	if unit.fly:
		return 1
	if is_water(to) and not unit.floats():
		return 99
	var climb: int = cells[to].h - cells[from].h
	if climb >= 2:
		return 99
	return 2 if climb == 1 and not unit.has("claws") and Defs.HEROES.has(unit.kind) else 1

## cell -> {"cost": int, "path": Array[Vector2i]}, not including the start.
func reachable(unit: BugUnit, budget: int) -> Dictionary:
	var best := {unit.pos: {"cost": 0, "path": []}}
	if unit.rooted or not unit.alive:
		return {}
	var open: Array[Vector2i] = [unit.pos]
	while not open.is_empty():
		var index := 0
		for i in open.size():
			if best[open[i]].cost < best[open[index]].cost:
				index = i
		var from: Vector2i = open.pop_at(index)
		# Sap and fire end a walk, so they can be a destination but never a shortcut.
		if from != unit.pos and not unit.fly and not unit.has("wax") and (cells[from].t == "sap" or cells[from].fire > 0):
			continue
		var next: Array[Vector2i] = []
		for dir in 6:
			next.append(Hex.neighbor(from, dir))
		if cells[from].t == "burrow":
			next.append(burrow_exit(from))
		for i in next.size():
			var to := next[i]
			if to == from or not cells.has(to) or at(to) != null:
				continue
			var cost := (1 if i == 6 else step_cost(unit, from, to)) + int(best[from].cost)
			if cost > budget or (best.has(to) and best[to].cost <= cost):
				continue
			best[to] = {"cost": cost, "path": best[from].path + [to]}
			if to not in open:
				open.append(to)
	best.erase(unit.pos)
	return best

## Steps from every cell to the nearest goal, the way this unit really walks: around
## water, cliffs and rocks. A straight line would leave it stuck behind them.
func trail(unit: BugUnit, goals: Array) -> Dictionary:
	var steps := {}
	var walls := {}
	for other in units:
		if other.alive and other.fixed: walls[other.pos] = true
	var ring_now: Array = []
	for goal in goals:
		if steps.has(goal): continue
		steps[goal] = 0
		ring_now.append(goal)
	while not ring_now.is_empty():
		var ring_next: Array = []
		for to: Vector2i in ring_now:
			for dir in 6:
				var from := Hex.neighbor(to, dir)
				if not cells.has(from) or steps.has(from) or walls.has(from): continue
				# The last step is an attack, so only the walk before it needs a way.
				if steps[to] > 0 and step_cost(unit, from, to) >= 99: continue
				if is_water(from) and not unit.fly and not unit.floats(): continue
				steps[from] = steps[to] + 1
				ring_next.append(from)
		ring_now = ring_next
	return steps

func move_budget(unit: BugUnit) -> int:
	return ap + unit.free_steps

func skill_cost(unit: BugUnit, skill: String) -> int:
	if (skill == "crush" and unit.has("jaw_saw")) or (skill == "roll_ball" and unit.has("ball_light")):
		return 2
	return Defs.SKILLS[skill].cost

func can_use(unit: BugUnit, skill: String) -> bool:
	if not unit.alive or outcome != "" or unit.team != side:
		return false
	if Defs.SKILLS[skill].get("ult", false):
		return bang >= Defs.BANG_MAX
	return not unit.acted and ap >= skill_cost(unit, skill)

## Cells the player can click for a skill. For "grab" the second click picks
## a drop cell from grab_drops().
func targets(unit: BugUnit, skill: String) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var data: Dictionary = Defs.SKILLS[skill]
	match data.target:
		"self":
			result.append(unit.pos)
		"adjacent", "grab":
			for dir in 6:
				var other := at(Hex.neighbor(unit.pos, dir))
				if other == null:
					continue
				if skill == "snap" and catapult(unit, dir) == other.pos: continue
				if skill in ["flip", "grab", "snap"] and (other.fixed or other.heavy):
					continue
				if skill == "crush" and other.team == BugUnit.PROP and other.kind != "puffball" and not raidable(other):
					continue
				if skill == "horn" and other.kind == "cocoon" and not raidable(other):
					continue
				if skill == "grab" and grab_drops(unit, other.pos).is_empty():
					continue
				result.append(other.pos)
		"dir":
			for dir in 6:
				if cells.has(Hex.neighbor(unit.pos, dir)):
					if skill == "dash" and dash_path(unit, dir).is_empty() and at(Hex.neighbor(unit.pos, dir)) == null:
						continue
					result.append(Hex.neighbor(unit.pos, dir))
		"cell":
			for cell in cells:
				var d := Hex.distance(unit.pos, cell)
				if d >= data.min and d <= data.max:
					result.append(cell)
		"pull":
			for dir in 6:
				var prey := hooked(unit, dir)
				if prey != null: result.append(prey.pos)
		"shot":
			for other in units:
				if other.alive and (other.team == foe() or raidable(other)) and Hex.distance(unit.pos, other.pos) <= skill_reach(unit, skill): result.append(other.pos)
		"ally":
			for other in units:
				if other.alive and other != unit and other.hp < other.max_hp and Hex.distance(unit.pos, other.pos) <= data.max \
						and (other.team == side or (other.kind == "cocoon" and not raidable(other))): result.append(other.pos)
		"place", "jump":
			for cell in cells:
				var d := Hex.distance(unit.pos, cell)
				if d < data.get("min", 1) or d > skill_reach(unit, skill) or at(cell) != null: continue
				if data.target == "jump" and is_water(cell) and not unit.floats(): continue
				if data.target == "place" and cells[cell].t == "burrow": continue
				result.append(cell)
		"swap":
			for other in units:
				if other.alive and other != unit and not other.fixed and not other.heavy \
						and Hex.distance(unit.pos, other.pos) <= data.max:
					result.append(other.pos)
	return result

func skill_reach(unit: BugUnit, skill: String) -> int:
	var extra := {"harpoon": ["hook_long", 2], "goo": ["goo_far", 2], "leap": ["spring", 2]}
	return Defs.SKILLS[skill].max + (extra[skill][1] if extra.has(skill) and unit.has(extra[skill][0]) else 0)

## First thing the harpoon meets in a direction; null when there is nothing to pull.
func hooked(unit: BugUnit, dir: int) -> BugUnit:
	var cell := unit.pos
	for step in skill_reach(unit, "harpoon"):
		cell = Hex.neighbor(cell, dir)
		if not cells.has(cell) or cells[cell].h - cells[unit.pos].h >= 2: return null
		var other := at(cell)
		if other != null: return other if (step > 0 and not other.fixed) or raidable(other) else null
	return null

## Where the catapult throws a neighbour: three cells on, or as far as the board goes.
func catapult(unit: BugUnit, dir: int) -> Vector2i:
	var landing := Hex.neighbor(unit.pos, dir)
	for step in 3:
		if not cells.has(Hex.neighbor(landing, dir)): break
		landing = Hex.neighbor(landing, dir)
	return landing

## In a duel the rival's cocoons are fair game for every beetle.
func raidable(unit: BugUnit) -> bool:
	return versus and unit.kind == "cocoon" and unit.owner == foe()

## Why a skill cannot be used on somebody; empty when there is nothing to explain.
func refusal(unit: BugUnit, skill: String, other: BugUnit) -> String:
	var data: Dictionary = Defs.SKILLS[skill]
	if other == null or other == unit or data.target == "self" or other.pos in targets(unit, skill): return ""
	var d := Hex.distance(unit.pos, other.pos)
	if data.target in ["adjacent", "grab", "dir"] and d > 1:
		return "Je daleko. Dojdi vedle něj." if data.target != "dir" else "Vyber směr na sousedním poli."
	if data.target in ["cell", "swap", "shot", "ally"] and d > skill_reach(unit, skill): return "Je dál než %d pole." % skill_reach(unit, skill) if skill_reach(unit, skill) > 1 else "Je daleko. Dojdi vedle něj."
	if data.target in ["place", "jump"]: return "Tady je obsazeno. Vyber volné pole."
	if data.target == "ally": return "Nic mu nechybí." if other.team == side or (other.kind == "cocoon" and not raidable(other)) else "Ošetřit jde jen vlastní tým."
	if data.target == "shot": return "Zamířit jde jen na soupeře."
	if data.target == "pull" and not other.fixed: return "Musí být v přímce, 2–%d pole daleko a nic před ním." % skill_reach(unit, skill)
	if data.target == "adjacent" and skill == "snap" and not other.fixed and not other.heavy: return "Za ním už není kam letět."
	if data.target == "cell" and d < data.min: return "Je moc blízko."
	if other.kind == "cocoon" and skill in ["horn", "crush"]: return "Vlastní kuklu nezraníš."
	if other.fixed: return "Je přirostlá k zemi, nehne se." if other.kind == "cocoon" else "Je pevně v zemi, nehne se."
	if other.heavy: return "Je moc těžká."
	return "Na tohle nepůsobí."

func grab_drops(unit: BugUnit, victim_cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var reach := 2 if unit.has("jaw_reach") else 1
	for cell in cells:
		var d := Hex.distance(unit.pos, cell)
		if d >= 1 and d <= reach and cell != victim_cell and at(cell) == null:
			result.append(cell)
	return result

func dash_path(unit: BugUnit, dir: int) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	var from := unit.pos
	for step in 4:
		var to := Hex.neighbor(from, dir)
		if not cells.has(to) or at(to) != null or step_cost(unit, from, to) >= 99:
			break
		path.append(to)
		from = to
	return path

func spray_cells(unit: BugUnit, dir: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var cell := unit.pos
	for step in (4 if unit.has("vent_wide") else 3):
		cell = Hex.neighbor(cell, dir)
		if not cells.has(cell) or cells[cell].h - cells[unit.pos].h >= 2:
			break
		result.append(cell)
	return result

## Cells an enemy intent will hit, evaluated against the current board.
func intent_cells(unit: BugUnit) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if unit.intent.is_empty() or not unit.alive:
		return result
	var dir: int = unit.intent.get("dir", 0)
	match unit.intent.kind:
		"bite", "slam", "sting":
			result.append(Hex.neighbor(unit.pos, dir))
		"scythe":
			for offset in [[-1, 0, 1], [-2, -1, 0, 1, 2], [-2, -1, 0, 1, 2, 3]][mini(unit.rage, 2)]:
				result.append(Hex.neighbor(unit.pos, dir + offset))
		"blast":
			for d in 6:
				result.append(Hex.neighbor(unit.pos, d))
		"shot", "roll":
			var cell := unit.pos
			for step in 12:
				cell = Hex.neighbor(cell, dir)
				if not cells.has(cell):
					break
				if unit.intent.kind == "roll" and step_cost(unit, cell - Hex.DIRS[dir], cell) >= 99 and not is_water(cell):
					if at(cell) != null:
						result.append(cell)
					break
				result.append(cell)
				if at(cell) != null:
					break
	return result.filter(func(c): return cells.has(c))

# --- player actions --------------------------------------------------------

## A dung ball starts in front of the beetle and rolls until it meets something.
func bowl(unit: BugUnit, dir: int) -> void:
	var cell := Hex.neighbor(unit.pos, dir)
	if not cells.has(cell): return
	var power := 3 if unit.has("ball_big") else 2
	var other := at(cell)
	if other != null:
		if other.kind == "cocoon" and versus and not raidable(other): return
		hurt(other, power, unit)
		push(other, dir, 1)
		return
	var ball := add_unit("ball", cell)
	ball.dir = dir
	ball.max_hp = power        # carries its punch along
	emit("ball", {"id": ball.id, "at": cell})
	settle(ball, true)
	push(ball, dir, 12)
	if ball.alive: die(ball, null, "crumble")

func heal(unit: BugUnit, amount: int) -> void:
	amount = mini(amount, unit.max_hp - unit.hp)
	if amount <= 0: return
	unit.hp += amount
	emit("heal", {"id": unit.id, "amount": amount, "hp": unit.hp})

func do_move(unit: BugUnit, to: Vector2i) -> bool:
	var routes := reachable(unit, move_budget(unit))
	if not routes.has(to) or outcome != "" or unit.team != side:
		return false
	var cost: int = routes[to].cost
	var free := mini(cost, unit.free_steps)
	unit.free_steps -= free
	ap -= cost - free
	chain = 0
	walk(unit, routes[to].path)
	return true

func walk(unit: BugUnit, path: Array) -> void:
	var from := unit.pos
	var walked: Array[Vector2i] = [from]
	unit.braced = false
	for cell in path:
		unit.dir = Hex.toward(unit.pos, cell)
		unit.pos = cell
		walked.append(cell)
		if cells[cell].fire > 0 and not unit.fly and not unit.has("wax"):
			break
		if cells[cell].t == "sap" and not unit.has("wax") and not unit.fly:
			break
	emit("walk", {"id": unit.id, "path": walked})
	settle(unit, false)

func use_skill(unit: BugUnit, skill: String, target: Vector2i, drop := Vector2i(99, 99)) -> bool:
	if not can_use(unit, skill) or target not in targets(unit, skill):
		return false
	if skill == "grab" and drop not in grab_drops(unit, target):
		return false
	chain = 0
	var ult: bool = Defs.SKILLS[skill].get("ult", false)
	if ult:
		bang = 0
	else:
		ap -= skill_cost(unit, skill)
		unit.acted = true
	var dir := Hex.toward(unit.pos, target) if target != unit.pos else unit.dir
	unit.dir = dir
	if skill != "brace":
		unit.braced = false
	var victim := at(target)
	emit("skill", {"id": unit.id, "skill": skill, "at": target, "dir": dir, "ult": ult})
	match skill:
		"horn":
			hurt(victim, 1, unit)
			push(victim, dir, 3 if unit.has("horn_long") else 2)
		"flip":
			var landing := unit.pos
			var throw := 2 if unit.has("horn_low") else 1
			for step in throw:
				var next := Hex.neighbor(landing, dir + 3)
				if not cells.has(next):
					break
				landing = next
			hurt(victim, 1, unit)
			toss(victim, landing, "flip")
		"grab":
			hurt(victim, 1, unit)
			toss(victim, drop, "grab")
		"crush":
			hurt(victim, 2 if victim.kind == "cocoon" else 3, unit)
		"whirl":
			ring(unit.pos, 1, 3, unit, false)
		"spray":
			var line := spray_cells(unit, dir)
			emit("spray", {"id": unit.id, "cells": line})
			line.reverse()
			for cell in line:
				var hit := at(cell)
				if hit != null:
					hurt(hit, 1, unit)
					push(hit, dir, 1)
				ignite_sap(cell)
			if unit.has("vent_wide") and not line.is_empty():
				ignite(line[-1])
		"lob":
			emit("lob", {"id": unit.id, "at": target, "big": false})
			if victim != null:
				scorch(victim, 2 if unit.has("vent_heavy") else 1, target, unit)
			ring(target, 0, 1, unit)
			ignite_sap(target)
		"bigbang":
			emit("lob", {"id": unit.id, "at": target, "big": true})
			if victim != null:
				scorch(victim, 3, target, unit)
			ring(target, 1, 1, unit)
			ignite(target)
			for d in 6:
				ignite(Hex.neighbor(target, d))
		"dash":
			var path := dash_path(unit, dir)
			if not path.is_empty():
				unit.pos = path[-1]
				emit("dash", {"id": unit.id, "path": path})
			var prey := at(Hex.neighbor(unit.pos, dir))
			if prey != null and unit.alive:
				hurt(prey, clampi(path.size(), 1, 3) + (1 if unit.has("fang") else 0), unit)
			settle(unit, false)
		"swap":
			var origin := unit.pos
			victim.pos = origin
			unit.pos = target
			emit("swap", {"id": unit.id, "other": victim.id, "a": target, "b": origin})
			if unit.has("spur") and victim.team == foe():
				hurt(victim, 1, unit)
			settle(victim, true)
			settle(unit, false)
		"blur":
			for other in team(foe()):
				if Hex.distance(other.pos, unit.pos) <= 2:
					stun(other)
					hurt(other, 1, unit)
		"bulldoze":
			bulldoze(unit, dir)
		"roll_ball":
			bowl(unit, dir)
		"avalanche":
			for turn_by in [0, -1, 1]:
				if unit.alive: bowl(unit, dir + turn_by)
		"heap":
			var ball := add_unit("ball", target)
			emit("ball", {"id": ball.id, "at": target})
			settle(ball, true)
		"harpoon":
			var gap := Hex.distance(unit.pos, target)
			emit("hook", {"id": unit.id, "at": target})
			hurt(victim, 1, unit)
			push(victim, dir + 3, gap - 1)
		"surge":
			var soaked := is_water(unit.pos)
			emit("surge", {"id": unit.id, "dir": dir})
			for turn_by in [0, -1, 1]:
				var cell := Hex.neighbor(unit.pos, dir + turn_by)
				if not cells.has(cell): continue
				if cells[cell].fire > 0:
					cells[cell].fire = 0
					emit("douse", {"at": cell})
				var other := at(cell)
				if other == null: continue
				if (soaked or unit.has("fins")) and (other.team == foe() or raidable(other)): hurt(other, 1, unit)
				push(other, dir + turn_by, 2)
		"vortex":
			var near := team(foe()).filter(func(u): return Hex.distance(u.pos, unit.pos) <= 3)
			near.sort_custom(func(a, b): return [Hex.distance(a.pos, unit.pos), a.id] < [Hex.distance(b.pos, unit.pos), b.id])
			for other: BugUnit in near:
				hurt(other, 1, unit)
				for step in 2:
					if not other.alive or Hex.distance(other.pos, unit.pos) <= 1: break
					var way := Hex.toward(other.pos, unit.pos)
					var next := Hex.neighbor(other.pos, way)
					if not cells.has(next) or at(next) != null: break
					push(other, way, 1)
		"balm":
			heal(victim, 3 if unit.has("balm_rich") else 2)
		"goo":
			emit("spit", {"id": unit.id, "at": target, "dir": Hex.toward(unit.pos, target)})
			hurt(victim, 2, unit)
			if victim.alive and not victim.fixed:
				victim.rooted = true
				emit("stuck", {"id": victim.id})
		"swarm":
			for other in team(side):
				heal(other, 1)
				other.shield = true
				emit("guard", {"id": other.id})
		"leap", "quake":
			unit.pos = target
			unit.rooted = false
			emit("leap", {"id": unit.id, "to": target, "big": skill == "quake"})
			if skill == "quake": ring(target, 2, 2, unit, false)
			else: ring(target, 1 if unit.has("hammer") else 0, 1, unit, false)
			settle(unit, false)
		"snap":
			hurt(victim, 1, unit)
			toss(victim, catapult(unit, dir), "flip")
		"brace":
			unit.braced = true
			emit("brace", {"id": unit.id})
	close_chain()
	check_outcome()
	return true

func bulldoze(unit: BugUnit, dir: int) -> void:
	for step in 5:
		var to := Hex.neighbor(unit.pos, dir)
		if not cells.has(to):
			break
		var blocker := at(to)
		if blocker != null:
			if blocker.kind == "cocoon" and not raidable(blocker):
				break
			hurt(blocker, 2, unit)
			if blocker.alive:
				push(blocker, dir, 1)
			if at(to) != null or not unit.alive:
				break
		if step_cost(unit, unit.pos, to) >= 99:
			break
		unit.pos = to
		emit("dash", {"id": unit.id, "path": [to]})
	settle(unit, false)

func close_chain() -> void:
	best_chain = maxi(best_chain, chain)
	if chain >= 2:
		style += chain
		emit("chain", {"count": chain})

# --- physics ---------------------------------------------------------------

func gain(amount: int) -> void:
	bang = mini(Defs.BANG_MAX, bang + amount)

func hurt(unit: BugUnit, amount: int, source: BugUnit = null, pierce := false) -> void:
	if unit == null or not unit.alive or amount <= 0:
		return
	if unit.kind in ["cap", "nail", "rock", "ball"]:
		return
	if unit.shield:
		unit.shield = false
		emit("shield", {"id": unit.id})
		return
	if not pierce:
		amount -= unit.armor
	if unit.braced:
		amount -= 1
	if amount <= 0:
		emit("blocked", {"id": unit.id})
		return
	if unit.gate > 0:
		amount = mini(amount, unit.hp - unit.gate)
		if amount <= 0:
			emit("blocked", {"id": unit.id})
			return
	unit.hp -= amount
	if unit.team == foe():
		chain += 1
		gain(1)
	emit("hurt", {"id": unit.id, "amount": amount, "hp": maxi(0, unit.hp)})
	if unit.hp <= 0:
		die(unit, source)
	if source != null and source.team != unit.team and unit.has("spikes") \
			and source.alive and Hex.distance(source.pos, unit.pos) == 1:
		hurt(source, 1)

func die(unit: BugUnit, source: BugUnit = null, how := "") -> void:
	if not unit.alive:
		return
	unit.alive = false
	unit.hp = 0
	unit.intent = {}
	emit("die", {"id": unit.id, "at": unit.pos, "how": how, "blast": unit.pos if unit.kind == "tick" and how == "" else blast})
	if unit.team == foe():
		kills += 1
		if how != "":
			chain += 1
			gain(1)
		if source != null and source.has("gland") and source.team == side:
			ap += 1
	if unit.kind == "cocoon":
		lost_cocoons += 1
	if unit.kind == "puffball":
		explode(unit.pos, 1)
	elif unit.kind == "tick" and how == "":
		explode(unit.pos, 2)

func explode(center: Vector2i, damage: int) -> void:
	depth += 1
	if depth < 40:
		chain += 1
		emit("explode", {"at": center, "power": damage})
		ignite_sap(center)
		ring(center, damage, 1)
	depth -= 1

## Damages and shoves everybody around a cell. Simultaneous damage first, so
## the direction order never decides who gets hit.
func ring(center: Vector2i, damage: int, distance: int, source: BugUnit = null, fiery := true) -> void:
	var caught: Array = []
	for dir in 6:
		var unit := at(Hex.neighbor(center, dir))
		if unit != null and unit != source:
			caught.append([unit, dir])
	for pair in caught:
		if damage > 0:
			scorch(pair[0], damage, center if fiery else NO_BLAST, source)
	var outer := blast
	blast = NO_BLAST
	for pair in caught:
		if pair[0].alive:
			push(pair[0], pair[1], distance)
	blast = outer

func push(unit: BugUnit, dir: int, distance: int) -> void:
	if unit == null or not unit.alive or unit.fixed:
		return
	if unit.braced:
		emit("blocked", {"id": unit.id})
		return
	depth += 1
	if depth > 40:
		depth -= 1
		return
	if unit.heavy:
		distance = mini(distance, 1)
	if unit.kind in ["cap", "ball"]:
		distance = 12
	var path: Array[Vector2i] = [unit.pos]
	var moving := true
	while distance > 0 and unit.alive and moving:
		distance -= 1
		var to := Hex.neighbor(unit.pos, dir)
		var wall: bool = not cells.has(to) or (cells[to].h > cells[unit.pos].h and not unit.fly)
		var other: BugUnit = null if wall else at(to)
		if wall or other != null:
			if path.size() > 1:
				emit("slide", {"id": unit.id, "path": path.duplicate()})
				path = [unit.pos]
			bump(unit, other, dir, to)
			moving = false
			break
		var drop: int = cells[unit.pos].h - cells[to].h
		unit.pos = to
		path.append(to)
		unit.rooted = false
		if drop >= 2 and not unit.fly and cells[to].t != "moss" and not is_water(to):
			emit("slide", {"id": unit.id, "path": path.duplicate()})
			path = [unit.pos]
			chain += 1
			emit("fall", {"id": unit.id})
			hurt(unit, 1, null, true)
			break
		if stops_here(unit):
			break
		# Nothing holds on ice: whatever was shoved slides on to its far end.
		if distance == 0 and cells[to].t == "ice" and not unit.fly and not unit.heavy:
			distance = 1
	if path.size() > 1:
		emit("slide", {"id": unit.id, "path": path.duplicate()})
	settle(unit, true)
	depth -= 1

func stops_here(unit: BugUnit) -> bool:
	if unit.fly:
		return false
	return is_water(unit.pos) or cells[unit.pos].t in ["burrow", "sap"]

func bump(unit: BugUnit, other: BugUnit, dir: int, to: Vector2i) -> void:
	chain += 1
	emit("bump", {"id": unit.id, "other": other.id if other != null else -1, "dir": dir, "at": to})
	if unit.kind in ["cap", "ball"]:
		if other != null:
			hurt(other, unit.max_hp if unit.kind == "ball" and unit.max_hp < 9 else 2)
			push(other, dir, 1)
		if unit.kind == "ball": die(unit, null, "crumble")
		return
	var soft: bool = cells[unit.pos].t == "moss" and other == null
	if not soft:
		hurt(unit, 3 if other != null and other.kind == "nail" else 1, null, true)
	if other != null:
		if other.kind in ["cap", "ball"]:
			push(other, dir, 12)
		else:
			hurt(other, 1, null, true)

## A thrown unit ignores everything in between and lands on `to`.
func toss(unit: BugUnit, to: Vector2i, style_name: String) -> void:
	if not unit.alive:
		return
	if unit.braced:
		emit("blocked", {"id": unit.id})
		return
	var other := at(to)
	if other == unit:
		return
	if other != null:
		emit("toss", {"id": unit.id, "to": to, "back": true, "style": style_name})
		chain += 1
		hurt(other, 2, null, true)
		hurt(unit, 3 if other.kind == "nail" else 1, null, true)
		if other.alive or not unit.alive:
			settle(unit, true)
			return
	unit.pos = to
	unit.rooted = false
	emit("toss", {"id": unit.id, "to": to, "back": false, "style": style_name})
	settle(unit, true)

## Applies the terrain a unit ended up on. `forced` = it did not choose to.
func settle(unit: BugUnit, forced: bool) -> void:
	if not unit.alive or unit.fly:
		return
	var cell: Dictionary = cells[unit.pos]
	if is_water(unit.pos) and not unit.floats():
		if unit.kind in ["cap", "ball"]:
			cell.bridge = true
			unit.alive = false
			emit("bridge", {"id": unit.id, "at": unit.pos})
			return
		emit("splash", {"id": unit.id, "at": unit.pos})
		if unit.heavy:
			if forced: hurt(unit, 3, null, true)
			return
		die(unit, null, "water")
		return
	if cell.t == "burrow" and forced:
		var out := burrow_exit(unit.pos)
		if out != unit.pos:
			var sitter := at(out)
			chain += 1
			if sitter != null and not sitter.fixed:
				hurt(sitter, 1)
				hurt(unit, 1)
			elif sitter == null:
				var entry := unit.pos
				unit.pos = out
				emit("tunnel", {"id": unit.id, "from": entry, "to": out})
	if cell.t == "sap" and not unit.has("wax") and unit.kind not in ["cap", "ball"] and not unit.fixed:
		unit.rooted = true
		emit("stuck", {"id": unit.id})
	if unit.alive and cells[unit.pos].fire > 0 and not unit.has("wax"):
		hurt(unit, 1)

func ignite(cell: Vector2i) -> void:
	if not cells.has(cell) or is_water(cell) or cells[cell].t == "ice":
		return
	var fresh: bool = cells[cell].fire == 0
	cells[cell].fire = maxi(2, cells[cell].fire)
	if fresh:
		emit("fire", {"at": cell})
	if cells[cell].t == "sap" and fresh:
		for dir in 6:
			ignite_sap(Hex.neighbor(cell, dir))

func ignite_sap(cell: Vector2i) -> void:
	if cells.has(cell) and cells[cell].t == "sap" and cells[cell].fire == 0:
		ignite(cell)

func stun(unit: BugUnit) -> void:
	if versus:
		unit.dazed = true
		emit("stun", {"id": unit.id})
		return
	if unit.intent.is_empty():
		return
	unit.intent = {}
	unit.dazed = true
	emit("stun", {"id": unit.id})

func check_outcome() -> void:
	if outcome != "":
		return
	if versus:
		judge()
		return
	if team(BugUnit.PLAYER).is_empty() or cocoons().is_empty():
		outcome = "lose"
	elif boss:
		if not units.any(func(u): return u.alive and u.kind == "mantis"):
			outcome = "win"
	elif team(BugUnit.ENEMY).is_empty() and spawns.is_empty() and waves.is_empty():
		outcome = "win"

# --- enemy phase -----------------------------------------------------------

## Duel: a player is beaten without beetles or without cocoons.
func judge() -> void:
	var beaten := [0, 1].map(func(who): return team(who).is_empty() or nests(who).is_empty())
	if beaten[0] and beaten[1]: crown(2)
	elif beaten[0]: crown(1)
	elif beaten[1]: crown(0)

func crown(who: int) -> void:
	winner = who
	outcome = "duel"

## What is left of a colony; decides a duel that ran out of rounds.
func strength(who: int) -> int:
	var total := 0
	for unit in team(who) + nests(who): total += unit.hp
	return total

func pass_turn() -> void:
	chain = 0
	burn()
	judge()
	if outcome != "": return
	for unit in team(side): unit.rooted = false
	bank[side] = bang
	side = foe()
	bang = bank[side]
	if side == BugUnit.PLAYER:
		turn += 1
		if turn > last_turn:
			turn = last_turn
			var gap := strength(0) - strength(1)
			crown(2 if gap == 0 else (0 if gap > 0 else 1))
			return
	ap = Defs.AP
	ready_team()
	emit("phase", {"who": "duel", "side": side})

func ready_team() -> void:
	for unit in team(side):
		unit.acted = unit.dazed
		unit.dazed = false
		unit.braced = false
		unit.free_steps = 2 if unit.has("legs") else 0

func end_turn() -> void:
	if outcome != "":
		return
	if versus:
		pass_turn()
		return
	if puzzle:
		outcome = "lose"
		return
	emit("phase", {"who": "enemy"})
	for unit in units.duplicate():
		if unit.alive and unit.team == BugUnit.ENEMY and not unit.intent.is_empty():
			chain = 0
			strike(unit)
			close_chain()
			check_outcome()
			if outcome != "":
				return
	burn()
	check_outcome()
	if outcome != "":
		return
	if turn >= last_turn and not boss:
		outcome = "win"
		return
	emerge()
	for unit in team(BugUnit.ENEMY):
		if unit.gate > 0 and unit.hp <= unit.gate:
			unit.gate -= unit.max_hp / 3
			unit.rage += 1
			emit("molt", {"id": unit.id, "rage": unit.rage})
		EnemyAI.plan(self, unit)
	plan_spawns()
	turn += 1
	ap = Defs.AP
	for unit in team(BugUnit.PLAYER):
		unit.acted = false
		unit.braced = false
		unit.rooted = false
		unit.free_steps = 2 if unit.has("legs") else 0
	check_outcome()
	emit("phase", {"who": "player"})

func strike(unit: BugUnit) -> void:
	var hits := intent_cells(unit)
	var kind: String = unit.intent.kind
	var dir: int = unit.intent.get("dir", unit.dir)
	unit.dir = dir
	unit.intent = {}
	# Nobody blows himself up for nothing: with an empty ring he waits for a better chance.
	if kind == "blast" and not hits.any(func(c): return at(c) != null and (at(c).team != BugUnit.PROP or at(c).kind == "cocoon")): return
	emit("strike", {"id": unit.id, "kind": kind, "dir": dir, "cells": hits})
	match kind:
		"bite":
			if not hits.is_empty(): hurt(at(hits[0]), 1, unit)
		"sting":
			if not hits.is_empty(): hurt(at(hits[0]), 2, unit)
		"slam":
			if not hits.is_empty():
				var victim := at(hits[0])
				hurt(victim, 2, unit)
				push(victim, dir, 1)
		"scythe":
			for cell in hits:
				hurt(at(cell), 2, unit)
		"shot":
			if not hits.is_empty(): hurt(at(hits[-1]), 1, unit)
		"blast":
			die(unit)
		"roll":
			var path: Array[Vector2i] = []
			for cell in hits:
				var other := at(cell)
				if other != null:
					if not path.is_empty():
						emit("dash", {"id": unit.id, "path": path.duplicate(), "roll": true})
						path.clear()
					hurt(other, 2, unit)
					push(other, dir, 1)
					break
				unit.pos = cell
				path.append(cell)
				if stops_here(unit):
					break
			if not path.is_empty():
				emit("dash", {"id": unit.id, "path": path, "roll": true})
			settle(unit, true)

func burn() -> void:
	for cell in cells:
		if cells[cell].fire > 0:
			var unit := at(cell)
			if unit != null and not unit.fly and not unit.has("wax"):
				hurt(unit, 1)
			cells[cell].fire -= 1
			if cells[cell].fire == 0:
				emit("douse", {"at": cell})

func emerge() -> void:
	var waiting: Array[Dictionary] = []
	for spawn in spawns:
		var sitter := at(spawn.at)
		if sitter != null:
			emit("block_spawn", {"at": spawn.at})
			hurt(sitter, 1)
			waiting.append(spawn)
			continue
		var unit := add_unit(spawn.kind, spawn.at)
		emit("emerge", {"id": unit.id, "at": spawn.at})
	spawns = waiting

func plan_spawns() -> void:
	if waves.is_empty():
		return
	for kind in waves.pop_front():
		var cell := spawn_cell()
		if cell != Vector2i(99, 99):
			spawns.append({"at": cell, "kind": kind})
			emit("omen", {"at": cell, "kind": kind})

func spawn_cell() -> Vector2i:
	var choices: Array[Vector2i] = []
	for cell in cells:
		if at(cell) != null or cells[cell].t != "dirt" or cells[cell].fire > 0 \
				or Hex.to_world(cell).x < 1.0 or spawns.any(func(s): return s.at == cell):
			continue
		if cocoons().any(func(c): return Hex.distance(c.pos, cell) < 2):
			continue
		choices.append(cell)
	if choices.is_empty():
		return Vector2i(99, 99)
	return choices[rng.randi_range(0, choices.size() - 1)]

func add_unit(kind: String, cell: Vector2i) -> BugUnit:
	var unit := BugUnit.new()
	unit.id = next_id
	next_id += 1
	unit.kind = kind
	unit.pos = cell
	var data: Dictionary
	if Defs.HEROES.has(kind):
		data = Defs.HEROES[kind]
	elif Defs.ENEMIES.has(kind):
		data = Defs.ENEMIES[kind]
		unit.team = BugUnit.ENEMY
		unit.dir = 3
	else:
		data = Defs.PROPS[kind]
		unit.team = BugUnit.PROP
	unit.hp = data.hp
	unit.max_hp = data.hp
	unit.fly = data.get("fly", false)
	unit.swim = data.get("swim", false)
	unit.fixed = data.get("fixed", false)
	unit.heavy = data.get("heavy", false)
	unit.gate = data.hp - data.plate if data.has("plate") else 0
	unit.armor = data.get("armor", 0)
	units.append(unit)
	return unit

# --- network and saved matches -----------------------------------------------------------------

const STATE := ["ap", "turn", "last_turn", "bang", "side", "bank", "versus", "next_id", "best_chain", "kills"]
const UNIT_STATE := ["id", "kind", "team", "owner", "pos", "hp", "max_hp", "dir", "fly", "swim", "fixed", "heavy", "armor",
	"alive", "acted", "braced", "rooted", "dazed", "shield", "free_steps"]

## Plain data for the wire. The guest gets the board itself instead of a seed,
## so both computers start from exactly the same state.
func pack() -> Dictionary:
	var data := {"cells": cells.duplicate(true), "units": []}
	for key in STATE: data[key] = get(key)
	for unit in units:
		var line := {}
		for key in UNIT_STATE: line[key] = unit.get(key)
		data.units.append(line)
	return data

## Returns null when the data is not a sane duel.
static func unpack(data: Dictionary) -> Battle:
	var b := Battle.new()
	if not (data.get("cells") is Dictionary and data.get("units") is Array): return null
	if data.cells.size() > 400 or data.units.size() > 60: return null
	for cell in data.cells:
		var info = data.cells[cell]
		if not (cell is Vector2i and info is Dictionary): return null
		if not (info.get("h") is int and info.get("fire") is int and info.get("bridge") is bool): return null
		if not (info.get("t") is String and Defs.TERRAIN.has(info.t)): return null
		b.cells[cell] = {"h": clampi(info.h, 0, 4), "t": info.t, "fire": info.fire, "bridge": info.bridge}
	for key in STATE:
		if typeof(data.get(key)) != typeof(b.get(key)): return null
		b.set(key, data[key])
	if b.side not in [0, 1] or b.bank.size() != 2 or not b.bank.all(func(n): return n is int): return null
	for line in data.units:
		if not line is Dictionary: return null
		var unit := BugUnit.new()
		for key in UNIT_STATE:
			if typeof(line.get(key)) != typeof(unit.get(key)): return null
			unit.set(key, line[key])
		if not (Defs.HEROES.has(unit.kind) or Defs.PROPS.has(unit.kind)) or not b.cells.has(unit.pos): return null
		if unit.max_hp < 1 or unit.max_hp > 99 or unit.team not in [0, 1, 2]: return null
		b.units.append(unit)
	if b.team(0).is_empty() or b.team(1).is_empty() or not b.versus: return null
	return b

## Fingerprint of everything the rules depend on.
func checksum() -> int:
	var state := [ap, turn, bang, side, bank, winner, outcome]
	for unit in units:
		state.append([unit.id, unit.pos, unit.hp, unit.dir, unit.alive, unit.acted, unit.braced, unit.rooted, unit.dazed, unit.free_steps, unit.shield])
	for cell in cells: state.append([cell, cells[cell].fire, cells[cell].bridge])
	return hash(state)
