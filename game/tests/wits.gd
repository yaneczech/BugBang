extends SceneTree
## Does the computer waste its attacks? Counts them by unit, in expeditions and in duels.
## MODE=raid|duel LEVEL=0.. GAMES=10 START=0 STRICT=1 Godot --headless --path . -s res://game/tests/wits.gd
## STRICT fails when anything is announced or used without a chance to matter.
const Bot := preload("res://game/tests/bot.gd")
var out := {}
func row(kind: String) -> Dictionary:
	return out.get_or_add(kind, {"acts": 0, "empty": 0, "own": 0, "missed": 0, "still": 0})
func number(label: String, otherwise: int) -> int:
	return int(OS.get_environment(label)) if OS.has_environment(label) else otherwise
func _init() -> void:
	OS.set_environment("BUGBANG_TEST", "1")
	var mode := OS.get_environment("MODE") if OS.has_environment("MODE") else "raid"
	var level := number("LEVEL", 1)
	var limit := Time.get_ticks_msec() + 50000
	var games := 0
	for game in range(number("START", 0), number("START", 0) + number("GAMES", 10)):
		if Time.get_ticks_msec() > limit: break
		var rng := RandomNumberGenerator.new(); rng.seed = game * 7919 + 11
		games += 1
		if mode == "raid": raid(game, level, rng)
		else: duel(game, level, rng)
	var wasted := 0
	for kind in out: wasted += out[kind].empty + out[kind].own
	print("WITS ", JSON.stringify({"mode": mode, "level": level, "games": games, "wasted": wasted, "units": out}))
	quit(1 if OS.has_environment("STRICT") and (wasted > 0 or games == 0 or out.is_empty()) else 0)

func pick(rng: RandomNumberGenerator) -> Array:
	var pool: Array = Defs.HEROES.keys(); var team := []
	for i in 3: team.append(pool.pop_at(rng.randi() % pool.size()))
	return team

func raid(game: int, level: int, rng: RandomNumberGenerator) -> void:
	var run := Run.start(pick(rng), 1000 + game * 13, level)
	for node in 3:
		var options := run.options()
		if options.is_empty() or run.finished != "": break
		run.current = options[rng.randi_range(0, options.size() - 1)]
		if run.nodes[run.current].type == "workshop": continue
		var b := run.make_battle()
		plans(b)
		while b.outcome == "" and b.turn < 20:
			b = Bot.bot_turn(b, 12.0, rng)
			b.take_log()
			for foe in b.team(BugUnit.ENEMY):
				if foe.intent.is_empty() or b.intent_cells(foe).any(func(c): return b.at(c) != null and b.at(c) != foe): continue
				var probe := b.clone()
				probe.strike(probe.unit_by_id(foe.id))
				if probe.take_log().any(func(e): return e.type in ["strike", "explode"]): row(foe.kind).missed += 1
			b.end_turn()
			if b.outcome == "": plans(b)
		if b.outcome != "win": b.outcome = "lose"
		run.settle_battle(b)

## What the enemies have just announced, before the player moves.
func plans(b: Battle) -> void:
	for foe in b.team(BugUnit.ENEMY):
		var line := row(foe.kind)
		if foe.intent.is_empty(): line.still += 1; continue
		line.acts += 1
		var hits := b.intent_cells(foe)
		if foe.intent.kind in ["shot", "roll"] and not hits.is_empty(): hits = [hits[-1]]
		var victims := hits.map(func(c): return b.at(c)).filter(func(u): return u != null and u != foe)
		if victims.any(func(u): return u.team == BugUnit.PLAYER or u.kind == "cocoon"): continue
		if victims.any(func(u): return u.team == BugUnit.ENEMY): line.own += 1
		else: line.empty += 1

func duel(game: int, level: int, rng: RandomNumberGenerator) -> void:
	var b := LevelGen.duel(Defs.BIOMES[game % Defs.BIOMES.size()].id, 9000 + game, pick(rng), pick(rng))
	while b.outcome == "":
		for step in 14:
			var plan := Rival.think(b, level, rng)
			if plan.is_empty(): break
			for c in plan:
				if b.outcome != "": break
				var u := b.unit_by_id(c.id)
				if c.t == "move": b.do_move(u, c.to); continue
				if c.skill == "brace": b.use_skill(u, c.skill, c.at, c.drop); continue
				var line := row(u.kind + "." + c.skill)
				var me := b.side
				var before := [health(b, me), health(b, 1 - me)]
				var stood := places(b, 1 - me)
				b.use_skill(u, c.skill, c.at, c.drop)
				line.acts += 1
				var lost: int = before[0] - health(b, me)
				var dealt: int = before[1] - health(b, 1 - me)
				var helped: bool = c.skill in ["swap", "heap", "swarm"] or stood != places(b, 1 - me)
				if lost > dealt and lost > 0: line.own += 1
				elif dealt <= 0 and lost >= 0 and not helped: line.empty += 1
		if b.outcome == "": b.end_turn()
		b.take_log()

func health(b: Battle, who: int) -> int:
	return b.strength(who)
func places(b: Battle, who: int) -> Array:
	return b.team(who).map(func(u): return [u.id, u.pos, u.rooted, u.dazed])
