extends SceneTree
## Random teams of greedy players: how often does a team with each beetle win?
## GAMES=60 START=0 Godot --headless --path . -s res://game/tests/balance.gd
const Greedy := preload("res://game/tests/greedy.gd")
func _init() -> void:
	var games := int(OS.get_environment("GAMES")) if OS.has_environment("GAMES") else 60
	var start := int(OS.get_environment("START"))
	var limit := Time.get_ticks_msec() + 48000
	var kinds: Array = Defs.HEROES.keys()
	var tally := {}
	var uses := {}
	for game in range(start, start + games):
		if Time.get_ticks_msec() > limit: break
		var rng := RandomNumberGenerator.new(); rng.seed = game * 7717 + 3
		var teams := []
		for who in 2:
			var pool := kinds.duplicate(); var team := []
			for i in 3: team.append(pool.pop_at(rng.randi() % pool.size()))
			teams.append(team)
		var b := LevelGen.duel(Defs.BIOMES[game % Defs.BIOMES.size()].id, 5000 + game, teams[0], teams[1])
		while b.outcome == "":
			for step in 8:
				var c := Greedy.think(b)
				if c.is_empty(): break
				if c.t == "skill": uses[c.skill] = uses.get(c.skill, 0) + 1
				var u := b.unit_by_id(c.id)
				if c.t == "move": b.do_move(u, c.to)
				else: b.use_skill(u, c.skill, c.at, c.drop)
				if b.outcome != "": break
			if b.outcome == "": b.end_turn()
			b.take_log()
		for who in 2:
			for kind in teams[who]:
				if not tally.has(kind): tally[kind] = [0.0, 0]
				tally[kind][0] += 1.0 if b.winner == who else 0.5 if b.winner == 2 else 0.0
				tally[kind][1] += 1
	print("BALANCE ", JSON.stringify(tally)); print("USES ", JSON.stringify(uses))
	quit()
