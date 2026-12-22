class_name Run
extends RefCounted
## One expedition: a branching map, three beetles and their parts.

## Automated tests keep their own files, so they can never touch the player's.
static var SAVE: String:
	get: return "user://%svyprava.json" % ("test_" if OS.has_environment("BUGBANG_TEST") else "")
const COLUMNS := [
	["battle"], ["battle", "battle"], ["elite", "workshop", "battle"],
	["battle", "battle"], ["workshop", "elite"], ["boss"],
]

var run_seed := 0
var hard := 1              # index to Defs.LEVELS
var heroes: Array = []     # {"kind", "hp", "max", "parts": {slot: id}}
var enamel := 40
var nodes: Array = []      # {"id", "col", "row", "type", "biome", "links": Array, "seed"}
var current := -1
var stats := {"kills": 0, "chain": 0, "battles": 0}
var finished := ""

static func start(kinds: Array, seed_value: int, level_of_run := 1) -> Run:
	var run := Run.new()
	run.hard = level_of_run
	run.run_seed = seed_value
	for kind in kinds:
		run.heroes.append({"kind": kind, "hp": Defs.HEROES[kind].hp, "max": Defs.HEROES[kind].hp, "parts": {}})
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var id := 0
	for col in COLUMNS.size():
		var types: Array = COLUMNS[col].duplicate()
		if types.size() > 1 and rng.randf() < 0.5:
			types.reverse()
		var lands: Array = Defs.BIOME_COLUMNS[col].duplicate()
		for row in types.size():
			run.nodes.append({"id": id, "col": col, "row": row, "rows": types.size(), "type": types[row],
				"biome": lands.pop_at(rng.randi_range(0, lands.size() - 1)) if not lands.is_empty() else "yard", "links": [], "seed": rng.randi_range(1, 999999)})
			id += 1
	for node in run.nodes:
		var next := run.nodes.filter(func(n): return n.col == node.col + 1)
		var here: float = (node.row + 0.5) / node.rows
		next.sort_custom(func(a, b): return absf((a.row + 0.5) / a.rows - here) < absf((b.row + 0.5) / b.rows - here))
		for i in mini(2, next.size()):
			node.links.append(next[i].id)
	return run

func options() -> Array:
	return [0] if current < 0 else nodes[current].links

func level() -> int:
	return maxi(0, nodes[current].col)

func make_battle() -> Battle:
	var node: Dictionary = nodes[current]
	var battle := LevelGen.build(node.biome, node.col, node.type, node.seed, hard)
	var zone := LevelGen.deploy_cells(battle)
	zone.sort_custom(func(a, b): return Hex.to_world(a).x > Hex.to_world(b).x)
	for i in heroes.size():
		var hero: Dictionary = heroes[i]
		var cell := zone[mini(i * 2, zone.size() - 1)]
		var unit := battle.add_unit(hero.kind, cell)
		unit.parts = hero.parts.values()
		unit.max_hp = hero.max
		unit.hp = hero.hp
		unit.shield = unit.has("mirror")
		unit.free_steps = 2 if unit.has("legs") else 0
		if unit.has("antenna"):
			battle.gain(3)
	for unit in battle.team(BugUnit.ENEMY):
		EnemyAI.plan(battle, unit)
	battle.plan_spawns()
	battle.take_log()
	return battle

## Writes the result of a battle back and returns the reward summary.
func settle_battle(battle: Battle) -> Dictionary:
	stats.kills += battle.kills
	stats.chain = maxi(stats.chain, battle.best_chain)
	stats.battles += 1
	for hero in heroes:
		for unit in battle.units:
			if unit.kind == hero.kind and unit.team == BugUnit.PLAYER:
				hero.hp = clampi(unit.hp + Defs.LEVELS[hard].rest, 1, hero.max)
	var elite: bool = nodes[current].type == "elite"
	var parts := {"base": 50 if elite else 30, "cocoons": battle.cocoons().size() * 10, "style": mini(battle.style * 2, 30)}
	enamel += parts.base + parts.cocoons + parts.style
	if battle.outcome == "lose":
		finished = "lose"
	elif nodes[current].type == "boss":
		finished = "win"
	return parts

func hero(kind: String) -> Dictionary:
	for entry in heroes:
		if entry.kind == kind:
			return entry
	return {}

func offers(count: int, salt: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed + current * 101 + salt
	var pool: Array = []
	for part in Defs.PARTS:
		var data: Dictionary = Defs.PARTS[part]
		if data.has("for") and hero(data["for"]).is_empty():
			continue
		if heroes.any(func(h): return part in h.parts.values()):
			continue
		pool.append(part)
	var result: Array = []
	while result.size() < count and not pool.is_empty():
		result.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return result

func fits(part: String, kind: String) -> bool:
	return Defs.PARTS[part].get("for", kind) == kind

func equip(part: String, kind: String) -> void:
	var entry := hero(kind)
	var slot: String = Defs.PARTS[part].slot
	if entry.parts.get(slot, "") == "plate":
		entry.max -= 2
		entry.hp = mini(entry.hp, entry.max)
	entry.parts[slot] = part
	if part == "plate":
		entry.max += 2
		entry.hp += 2

func save() -> void:
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify({"seed": run_seed, "hard": hard, "heroes": heroes, "enamel": enamel, "nodes": nodes,
		"current": current, "stats": stats}))

static func forget() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

static func resume() -> Run:
	if not FileAccess.file_exists(SAVE):
		return null
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not data is Dictionary or not data.has_all(["seed", "heroes", "enamel", "nodes", "current", "stats"]):
		return null
	var run := Run.new()
	run.run_seed = int(data.seed)
	run.enamel = int(data.enamel)
	run.hard = clampi(int(data.get("hard", 1)), 0, Defs.LEVELS.size() - 1)
	run.current = int(data.current)
	for key in data.stats:
		run.stats[key] = int(data.stats[key])
	for entry in data.heroes:
		run.heroes.append({"kind": entry.kind, "hp": int(entry.hp), "max": int(entry.max), "parts": entry.parts})
	for node in data.nodes:
		for key in ["id", "col", "row", "rows", "seed"]:
			node[key] = int(node[key])
		node.links = node.links.map(func(v): return int(v))
		run.nodes.append(node)
	return run
