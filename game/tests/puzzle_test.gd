extends SceneTree
## Every riddle can be solved for its par, never cheaper, and its hints lead to the solution.
## START=0 GAMES=24 Godot --headless --path . -s res://game/tests/puzzle_test.gd
var bad := 0
func expect(ok: bool, what: String) -> void:
	if not ok: bad += 1; print("FAIL  ", what)
func _init() -> void:
	var from := int(OS.get_environment("START"))
	var to := mini(Puzzles.LIST.size(), from + (int(OS.get_environment("GAMES")) if OS.has_environment("GAMES") else 99))
	expect(Puzzles.LIST.size() == 24, "there are 24 riddles, not %d" % Puzzles.LIST.size())
	var names := {}
	for riddle in Puzzles.LIST:
		names[riddle.id] = true; names[riddle.title] = true
		expect(riddle.par <= riddle.ap and riddle.plan.size() >= 1, "%s has a sane budget" % riddle.title)
	expect(names.size() == Puzzles.LIST.size() * 2, "ids and titles are unique")
	for index in range(from, to):
		var riddle: Dictionary = Puzzles.LIST[index]
		var b := Puzzles.make(index)
		expect(b.outcome == "" and b.team(1).size() > 0 and b.cocoons().size() == 1 and b.team(0).size() == (2 if riddle.pair != "" else 1), "%s is set up" % riddle.title)
		for step in riddle.plan:
			var unit := b.unit_by_id(step[0])
			if unit.pos != step[1]: expect(b.do_move(unit, step[1]) and unit.pos == step[1], "%s: %s gets to %s" % [riddle.title, unit.kind, step[1]])
			expect(b.use_skill(unit, step[2], step[3], step[4]), "%s: %s works" % [riddle.title, step[2]])
		expect(b.outcome == "win" and riddle.ap - b.ap == riddle.par, "%s: the plan wins for par (%s, %d of %d)" % [riddle.title, b.outcome, riddle.ap - b.ap, riddle.par])
		# Nothing cheaper: with one point less than par there is no solution.
		var tight := Puzzles.make(index); tight.ap = riddle.par - 1
		var s := Solver.solve(tight, 60000)
		expect(s.plan.is_empty(), "%s goes for %d as well: %s" % [riddle.title, s.best, s.plan])
		var loose := Solver.solve(Puzzles.make(index), 60000)
		print("%-20s ap %d par %d, %d ways%s" % [riddle.title, riddle.ap, riddle.par, loose.ways.size(), "" if loose.nodes <= loose.limit else " (search cut short)"])
		var idle := Puzzles.make(index); idle.end_turn()
		expect(idle.outcome == "lose", "giving up is not a win")
	print("PUZZLES PASS" if bad == 0 else "PUZZLES FAILED %d" % bad)
	quit(bad)
