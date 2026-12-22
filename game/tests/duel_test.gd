extends SceneTree
## Two greedy players fight duels; checks symmetry, determinism and balance.
## GAMES=12 START=0 Godot --headless --path . -s res://game/tests/duel_test.gd
const Greedy := preload("res://game/tests/greedy.gd")
var bad := 0
func _initialize() -> void:
	var games := int(OS.get_environment("GAMES")) if OS.has_environment("GAMES") else 12
	var start := int(OS.get_environment("START"))
	var wins := [0, 0, 0]
	var rounds := 0
	var kinds: Array = Defs.HEROES.keys()
	for game in range(start, start + games):
		var biome: String = Defs.BIOMES[game % Defs.BIOMES.size()].id
		# Every beetle gets its turn; both sides field the same three.
		var team := [kinds[game % kinds.size()], kinds[(game + 1 + game / 8 % 3) % kinds.size()], kinds[(game + 5) % kinds.size()]]
		var battle := LevelGen.duel(biome, 1000 + game * 37, team, team)
		if battle == null: expect(false, "board %d" % game); continue
		for cell in battle.cells:
			if not battle.cells.has(-cell) or battle.cells[cell] != battle.cells[-cell]: expect(false, "symmetry %d" % game); break
		expect(battle.nests(0).size() == 2 and battle.nests(1).size() == 2, "two cocoons each")
		# The mirror plays only from the wire format and from commands.
		var mirror := Battle.unpack(bytes_to_var(var_to_bytes(battle.pack())))
		expect(mirror != null and mirror.checksum() == battle.checksum(), "state survives the wire")
		var turns := 0
		while battle.outcome == "" and turns < 60:
			for step in 8:
				var command := Greedy.think(battle)
				if command.is_empty(): break
				obey(battle, command); obey(mirror, command)
				if battle.outcome != "": break
			if battle.outcome == "":
				battle.end_turn(); mirror.end_turn()
			turns += 1
			battle.take_log(); mirror.take_log()
			if battle.checksum() != mirror.checksum(): expect(false, "in step, game %d turn %d" % [game, turns]); break
		expect(battle.outcome == "duel" and battle.winner in [0, 1, 2], "game %d ends" % game)
		wins[battle.winner] += 1
		rounds += battle.turn
		print("%-6s seed %d  winner %d  round %d  hp %d:%d" % [biome, game, battle.winner, battle.turn, battle.strength(0), battle.strength(1)])
	print("WINS ", wins, "  rounds ", float(rounds) / games)
	print("DUEL PASS" if bad == 0 else "DUEL FAILED %d" % bad)
	quit(bad)
func expect(ok: bool, what: String) -> void:
	if not ok: bad += 1; print("FAIL  ", what)
func obey(b: Battle, c: Dictionary) -> void:
	var unit := b.unit_by_id(c.id)
	expect(b.do_move(unit, c.to) if c.t == "move" else b.use_skill(unit, c.skill, c.at, c.drop), "legal command")
