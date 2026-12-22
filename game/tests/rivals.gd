extends SceneTree
## Levels of the computer against each other: A=2 B=1 GAMES=10 START=0 Godot --headless --path . -s res://game/tests/rivals.gd
func _init() -> void:
	var levels := [int(OS.get_environment("A")), int(OS.get_environment("B"))]
	var start := int(OS.get_environment("START"))
	var limit := Time.get_ticks_msec() + 50000
	var out := {"pair": levels, "games": 0, "score": 0.0, "first": 0.0, "turns": 0, "heroes": {}, "slowest": 0, "bad": 0}
	for game in range(start, start + int(OS.get_environment("GAMES"))):
		if Time.get_ticks_msec() > limit: break
		var rng := RandomNumberGenerator.new(); rng.seed = game * 7717 + 3
		var teams := []
		for who in 2:
			var pool: Array = Defs.HEROES.keys(); var team := []
			for i in 3: team.append(pool.pop_at(rng.randi() % pool.size()))
			teams.append(team)
		var biome: String = Defs.BIOMES[game % Defs.BIOMES.size()].id
		var b := LevelGen.duel(biome, 9000 + game, teams[0], teams[1])
		var swap := (game / Defs.BIOMES.size()) % 2      # both levels start equally often
		while b.outcome == "":
			var level: int = levels[b.side if swap == 0 else 1 - b.side]
			for step in 14:
				var t := Time.get_ticks_msec()
				var plan := Rival.think(b, level, rng)
				out.slowest = maxi(out.slowest, Time.get_ticks_msec() - t)
				if plan.is_empty(): break
				for c in plan:
					if b.outcome != "": break
					var u := b.unit_by_id(c.id)
					var fine := b.do_move(u, c.to) if c.t == "move" else b.use_skill(u, c.skill, c.at, c.drop)
					if not fine: out.bad += 1
				if b.outcome != "": break
				if step == 13: out.bad += 1      # must end by itself
			if b.outcome == "": b.end_turn()
			b.take_log()
		var won := 0.5 if b.winner == 2 else float(b.winner == 0)
		out.games += 1; out.turns += b.turn; out.first += won
		for who in 2:
			for kind in teams[who]:
				var row: Array = out.heroes.get_or_add(kind, [0, 0.0]); row[0] += 1; row[1] += won if who == 0 else 1.0 - won
		out.score += won if swap == 0 else 1.0 - won
	print("RIVALS ", JSON.stringify(out))
	quit()
