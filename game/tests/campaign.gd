extends SceneTree
## How hard an expedition is: whole runs played by a bot, one line of JSON per process.
## HARD=1 SLOPPY=25 GAMES=20 START=0 Godot --headless --path . -s res://game/tests/campaign.gd
const Bot := preload("res://game/tests/bot.gd")
func number(label: String, otherwise: float) -> float:
	return float(OS.get_environment(label)) if OS.has_environment(label) else otherwise
func _init() -> void:
	OS.set_environment("BUGBANG_TEST", "1")
	var start := int(number("START", 0))
	var sloppy := number("SLOPPY", 25)
	var limit := Time.get_ticks_msec() + int(number("LIMIT", 50)) * 1000
	var kinds: Array = Defs.HEROES.keys()
	var out := {"hard": number("HARD", 1), "sloppy": sloppy, "runs": 0, "wins": 0, "nodes": {}, "biomes": {}, "heroes": {}}
	for game in range(start, start + int(number("GAMES", 20))):
		if Time.get_ticks_msec() > limit: break
		var rng := RandomNumberGenerator.new(); rng.seed = game * 7919 + 11
		var pool := kinds.duplicate(); var team := []
		for i in 3: team.append(pool.pop_at(rng.randi() % pool.size()))
		var run := Run.start(team, 1000 + game * 13)
		if "hard" in run: run.set("hard", int(out.hard))
		while run.finished == "":
			var options := run.options()
			run.current = options[rng.randi_range(0, options.size() - 1)]
			var node: Dictionary = run.nodes[run.current]
			if node.type == "workshop":
				for hero in run.heroes: hero.hp = mini(hero.max, hero.hp + 3)
			else:
				var b := run.make_battle()
				var cocoons := b.cocoons().size()
				while b.outcome == "" and b.turn < 20:
					b = Bot.bot_turn(b, sloppy, rng)
					b.end_turn()
				for entry in [["nodes", "%d %s" % [node.col, node.type]], ["biomes", node.biome]]:
					var row: Array = out[entry[0]].get_or_add(entry[1], [0, 0, 0, 0])
					row[0] += 1; row[1] += int(b.outcome == "win"); row[2] += b.cocoons().size(); row[3] += cocoons
				if b.outcome != "win": b.outcome = "lose"
				run.settle_battle(b)
			if run.finished == "":
				var offer := run.offers(3, 1)
				for hero in run.heroes:
					if not offer.is_empty() and run.fits(offer[0], hero.kind): run.equip(offer[0], hero.kind); break
		out.runs += 1; out.wins += int(run.finished == "win")
		for kind in team:
			var row: Array = out.heroes.get_or_add(kind, [0, 0]); row[0] += 1; row[1] += int(run.finished == "win")
	print("CAMPAIGN ", JSON.stringify(out))
	quit()
