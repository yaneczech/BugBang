class_name LevelGen

static func build(biome: String, level: int, kind: String, level_seed: int, hard := 1) -> Battle:
	for attempt in 60:
		var battle := attempt_build(biome, level, kind, level_seed + attempt * 7919, hard)
		if battle != null:
			return battle
	push_error("Level generation failed")
	return null

static func attempt_build(biome: String, level: int, kind: String, level_seed: int, hard := 1) -> Battle:
	var b := Battle.new()
	var temper: Dictionary = Defs.LEVELS[hard]
	b.level = hard
	b.rng.seed = level_seed
	var rng := b.rng
	var noise := FastNoiseLite.new()
	noise.seed = level_seed
	noise.frequency = 0.17
	for r in range(-3, 4):
		for q in range(-8, 9):
			var cell := Vector2i(q, r)
			var at := Hex.to_world(cell)
			if absf(at.x) > 7.9 - absf(at.y) * 0.32:
				continue
			var n := noise.get_noise_2d(at.x * 1.7, at.y * 1.7) + (0.10 if biome == "stump" else 0.0)
			if biome == "sand": n *= 1.35       # dunes
			if biome == "frost": n *= 0.7
			var h := 1
			if n > 0.17: h = 2
			if n > 0.34: h = 3
			if n < -0.24: h = 0
			b.cells[cell] = {"h": h, "t": "dirt", "fire": 0, "bridge": false}
	var free: Array = b.cells.keys()

	match biome:
		"pond":
			blob(b, rng, "water", rng.randi_range(6, 8), 0)
			blob(b, rng, "water", 3, 0)
		"sand": blob(b, rng, "water", 2, 0)
		"frost":
			blob(b, rng, "ice", rng.randi_range(8, 10), 1)
			blob(b, rng, "ice", rng.randi_range(4, 5), 1)
			blob(b, rng, "water", 3, 0)
		_: blob(b, rng, "water", rng.randi_range(3, 4), 0)
	blob(b, rng, "moss", {"stump": 8, "sand": 3, "embers": 3}.get(biome, 5), -1)
	if biome not in ["sand", "frost"]: blob(b, rng, "sap", 4 if biome == "stump" else 2, -1)
	if biome == "embers":
		for i in 2: coals(b, rng, rng.randi_range(2, 3), -4.0, 5.5)
	var holes := 0
	for tries in 60:
		var cell: Vector2i = free[rng.randi_range(0, free.size() - 1)]
		if b.cells[cell].t != "dirt" or absf(Hex.to_world(cell).x) > 6.0:
			continue
		var far := true
		for other in b.cells:
			if b.cells[other].t == "burrow" and Hex.distance(other, cell) < 5:
				far = false
		if far:
			b.cells[cell].t = "burrow"
			holes += 1
			if holes == 2:
				break
	if holes < 2:
		return null

	# Cocoons sit in the middle-left so that both sides have to reach for them.
	place(b, rng, "cocoon", 3 if kind != "boss" else temper.nests, -4.6, 0.4, 2)
	place(b, rng, "puffball", rng.randi_range(2, 3) + (1 if kind == "elite" else 0), -3.0, 5.5, 2)
	place(b, rng, "nail", 2 if biome == "sand" else 1, -2.0, 5.0, 1)
	place(b, rng, "rock", rng.randi_range(1, 2), -5.0, 5.5, 1)
	place(b, rng, "cap", 3 if biome == "sand" else 1, -2.5, 3.0, 1)
	if b.cocoons().size() < 2:
		return null

	if not connected(b):
		return null
	b.boss = kind == "boss"
	if b.boss:
		b.last_turn = 99
		if not place(b, rng, "mantis", 1, 3.0, 6.0, 1):
			return null
		var queen: BugUnit = b.units[-1]
		queen.max_hp = temper.plate * 3
		queen.hp = queen.max_hp
		queen.gate = temper.plate * 2
	var roster: Array[String] = ["ant"]
	if level >= 1: roster.append_array(["stinkbug", "tick"])
	if level >= 2: roster.append_array(["wasp", "soldier"])
	if level >= 3: roster.append("pillbug")
	var budget: int = maxi(4, 6 + level * 5 / 2 + (3 if kind == "elite" else 0) + temper.budget)
	if b.boss:
		budget = 4 + maxi(0, temper.budget)
	for enemy in draft(rng, roster, budget, 7):
		place(b, rng, enemy, 1, 1.5, 7.0, 1)
	var wave_budget: int = maxi(2, 2 + level + (1 if kind == "elite" else 0) + temper.wave)
	for wave in (6 if b.boss else Defs.TURNS - 2):
		b.waves.append(draft(rng, roster, temper.boss_wave if b.boss else wave_budget, 3))
	return b

static func draft(rng: RandomNumberGenerator, roster: Array[String], budget: int, limit: int) -> Array:
	var result: Array = []
	while budget >= 2 and result.size() < limit:
		var pick := roster[rng.randi_range(0, roster.size() - 1)]
		var cost: int = Defs.ENEMIES[pick].cost
		if cost > budget:
			pick = "ant"
			cost = 2
		budget -= cost
		result.append(pick)
	return result

## Glowing coals: ordinary soil that never stops burning.
static func coals(b: Battle, rng: RandomNumberGenerator, count: int, from_x: float, to_x: float) -> void:
	var choices: Array = b.cells.keys().filter(func(c): return b.cells[c].t == "dirt" and Hex.to_world(c).x > from_x and Hex.to_world(c).x < to_x)
	var cell: Vector2i = choices[rng.randi_range(0, choices.size() - 1)]
	for i in count:
		b.cells[cell].fire = Defs.COALS
		var next: Array = range(6).map(func(d): return Hex.neighbor(cell, d)).filter(func(c): return c in choices and b.cells[c].fire == 0)
		if next.is_empty(): return
		cell = next[rng.randi_range(0, next.size() - 1)]

static func blob(b: Battle, rng: RandomNumberGenerator, terrain: String, count: int, height: int) -> void:
	var keys: Array = b.cells.keys()
	var seed_cell: Vector2i = keys[rng.randi_range(0, keys.size() - 1)]
	for tries in 40:
		if b.cells[seed_cell].t == "dirt" and absf(Hex.to_world(seed_cell).x) < 4.5:
			break
		seed_cell = keys[rng.randi_range(0, keys.size() - 1)]
	var open: Array[Vector2i] = [seed_cell]
	var level_height: int = b.cells[seed_cell].h
	while count > 0 and not open.is_empty():
		var cell: Vector2i = open.pop_at(rng.randi_range(0, open.size() - 1))
		if b.cells[cell].t != "dirt":
			continue
		b.cells[cell].t = terrain
		if height >= 0:
			b.cells[cell].h = height
		elif terrain == "sap":
			b.cells[cell].h = level_height
		count -= 1
		for dir in 6:
			var next := Hex.neighbor(cell, dir)
			if b.cells.has(next) and b.cells[next].t == "dirt":
				open.append(next)

static func place(b: Battle, rng: RandomNumberGenerator, kind: String, count: int, from_x: float, to_x: float, gap: int) -> bool:
	var keys: Array = b.cells.keys()
	var placed := 0
	for tries in 200:
		if placed == count:
			break
		var cell: Vector2i = keys[rng.randi_range(0, keys.size() - 1)]
		var x := Hex.to_world(cell).x
		if x < from_x or x > to_x or b.at(cell) != null or b.cells[cell].fire > 0 or b.cells[cell].t not in ["dirt", "moss"]:
			continue
		if kind == "cocoon" and absf(Hex.to_world(cell).y) > 3.2:
			continue
		if b.units.any(func(u): return Hex.distance(u.pos, cell) < gap or (u.kind == kind and u.team == BugUnit.PROP and Hex.distance(u.pos, cell) < 3)):
			continue
		b.add_unit(kind, cell)
		placed += 1
	return placed == count

## Free cells on the left edge, best suited for deployment.
static func deploy_cells(b: Battle) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell in b.cells:
		if Hex.to_world(cell).x < -3.4 and b.at(cell) == null and b.cells[cell].fire == 0 and b.cells[cell].t in ["dirt", "moss"]:
			result.append(cell)
	return result

static func connected(b: Battle) -> bool:
	var zone := deploy_cells(b)
	if zone.size() < 6:
		return false
	var scout := BugUnit.new()
	scout.pos = zone[zone.size() / 2]
	var reach := b.reachable(scout, 60)
	if not zone.all(func(c): return c == scout.pos or reach.has(c)):
		return false
	var dry := 0
	for cell in b.cells:
		if not b.is_water(cell) and b.at(cell) == null and b.cells[cell].fire == 0:
			dry += 1
	return reach.size() > dry * 0.9

# --- duel --------------------------------------------------------------------

## Point-symmetric board: whatever one player has, the other one has too.
static func duel(biome: String, level_seed: int, first: Array, second: Array) -> Battle:
	for attempt in 80:
		var battle := attempt_duel(biome, level_seed + attempt * 7919, first, second)
		if battle != null: return battle
	push_error("Duel generation failed")
	return null

static func attempt_duel(biome: String, level_seed: int, first: Array, second: Array) -> Battle:
	var b := Battle.new()
	b.versus = true
	b.rng.seed = level_seed
	var rng := b.rng
	var noise := FastNoiseLite.new()
	noise.seed = level_seed
	noise.frequency = 0.17
	for r in range(-3, 4):
		for q in range(-8, 9):
			var cell := Vector2i(q, r)
			var at := Hex.to_world(cell) * 1.7
			if absf(at.x / 1.7) > 7.9 - absf(at.y / 1.7) * 0.32: continue
			var n := (noise.get_noise_2d(at.x, at.y) + noise.get_noise_2d(-at.x, -at.y)) * 0.75
			b.cells[cell] = {"h": 3 if n > 0.34 else (2 if n > 0.16 else (0 if n < -0.24 else 1)), "t": "dirt", "fire": 0, "bridge": false}
	twin_blob(b, rng, "water", {"pond": 4, "sand": 1}.get(biome, 2), true)
	if biome == "frost": twin_blob(b, rng, "ice", 6, false)
	twin_blob(b, rng, "moss", 4 if biome == "stump" else 2 if biome == "sand" else 3, false)
	if biome not in ["sand", "frost"]: twin_blob(b, rng, "sap", 2 if biome == "stump" else 1, false)
	if biome == "embers":
		if not twin(b, rng, -3.5, -0.5, func(cell): b.cells[cell].fire = Defs.COALS): return null
	if not twin(b, rng, -5.5, -2.0, func(cell): b.cells[cell].t = "burrow"): return null
	var nests: Array = []
	for i in 2:
		if not twin(b, rng, -7.2, -4.6, func(cell): nests.append(b.add_unit("cocoon", cell)), 3): return null
	for unit in nests:
		unit.owner = 0 if Hex.to_world(unit.pos).x < 0.0 else 1
		unit.hp = Defs.DUEL_COCOON_HP
		unit.max_hp = unit.hp
	for prop in ["puffball", "nail", "cap"] + (["rock"] if biome != "pond" else []) + (["cap"] if biome == "sand" else []):
		if not twin(b, rng, -4.0, -0.8, func(cell): b.add_unit(prop, cell), 2): return null
	var spots: Array = []
	for i in 3:
		if not twin(b, rng, -5.2, -3.0, func(cell): spots.append(cell), 1, spots): return null
	for i in 3:
		b.add_unit(first[i], spots[i * 2])
	for i in 3:
		var unit := b.add_unit(second[i], spots[i * 2 + 1])
		unit.team = BugUnit.ENEMY
		unit.dir = 3
	var walker := b.team(0)[0]
	var reach := b.reachable(walker, 80)
	var dry := 0
	for cell in b.cells:
		if not b.is_water(cell) and b.at(cell) == null and b.cells[cell].fire == 0: dry += 1
	if reach.size() < dry * 0.92: return null
	b.last_turn = Defs.DUEL_ROUNDS
	b.ap = Defs.DUEL_FIRST_AP
	return b

## Calls `put` for a free cell between two x and then for its mirror image.
static func twin(b: Battle, rng: RandomNumberGenerator, from_x: float, to_x: float, put: Callable, gap := 2, taken: Array = []) -> bool:
	var choices: Array = b.cells.keys().filter(func(cell):
		var x := Hex.to_world(cell).x
		return x >= from_x and x <= to_x and b.cells.has(-cell) and b.cells[cell].t in ["dirt", "moss"] and b.cells[cell].fire == 0 and cell not in taken \
			and Hex.distance(cell, -cell) >= gap and not b.units.any(func(u): return Hex.distance(u.pos, cell) < gap))
	if choices.is_empty(): return false
	var cell: Vector2i = choices[rng.randi_range(0, choices.size() - 1)]
	put.call(cell)
	put.call(-cell)
	return true

static func twin_blob(b: Battle, rng: RandomNumberGenerator, terrain: String, count: int, sunk: bool) -> void:
	var starts: Array = b.cells.keys().filter(func(c): return Hex.to_world(c).x < -0.5 and Hex.to_world(c).x > -4.5 and b.cells[c].t == "dirt")
	var open: Array = [starts[rng.randi_range(0, starts.size() - 1)]]
	var height: int = b.cells[open[0]].h
	while count > 0 and not open.is_empty():
		var cell: Vector2i = open.pop_at(rng.randi_range(0, open.size() - 1))
		if b.cells[cell].t != "dirt" or not b.cells.has(-cell): continue
		for one in [cell, -cell]:
			b.cells[one].t = terrain
			if sunk: b.cells[one].h = 0
			elif terrain in ["sap", "ice"]: b.cells[one].h = height
		count -= 1
		for dir in 6:
			var next := Hex.neighbor(cell, dir)
			if b.cells.has(next): open.append(next)
