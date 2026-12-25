class_name Solver
## Finds how a single turn can drive every enemy off a small board.
## Used to pick the puzzles and to prove that each of them can be solved.

const NOWHERE := Vector2i(99, 99)
var nodes := 0
var limit := 60000
var deep := 9            # how many blows it may try in a row
var enough := 9999       # stops after so many ways
var best := 99            # fewest action points of any solution
var plan: Array = []      # and its steps: [id, cell to act from, skill, target, drop]
var ways := {}            # last blows that win, as text; few of them make a good riddle
var seen := {}

static func solve(b: Battle, most := 60000, blows := 9, plenty := 9999) -> Solver:
	var s := Solver.new()
	s.limit = most
	s.deep = blows
	s.enough = plenty
	s.dig(b, [], b.ap)
	return s

func dig(b: Battle, steps: Array, start: int) -> void:
	for hero in b.team(BugUnit.PLAYER):
		var hopes: Array = Defs.HEROES[hero.kind].skills + [Defs.HEROES[hero.kind].ult]
		hopes = hopes.filter(func(id): return b.can_use(hero, id))
		if hopes.is_empty(): continue
		var spots: Array = [hero.pos] + b.reachable(hero, b.move_budget(hero)).keys()
		for spot in spots:
			var here := b
			if spot != hero.pos:
				here = b.clone()
				if not here.do_move(here.unit_by_id(hero.id), spot): continue
				here.log.clear()
			var actor := here.unit_by_id(hero.id)
			if not actor.alive or here.outcome != "": continue
			for id in hopes:
				if not here.can_use(actor, id): continue
				for target in here.targets(actor, id):
					for drop in (here.grab_drops(actor, target) if id == "grab" else [NOWHERE]):
						nodes += 1
						if nodes > limit or ways.size() > enough: return
						var trial := here.clone()
						if not trial.use_skill(trial.unit_by_id(hero.id), id, target, drop): continue
						trial.log.clear()
						var path := steps + [[hero.id, spot, id, target, drop]]
						if trial.outcome == "win":
							ways[str(path)] = start - trial.ap
							if start - trial.ap < best or (start - trial.ap == best and path.size() < plan.size()): best = start - trial.ap; plan = path
						elif trial.outcome == "" and path.size() < deep:
							var mark := trial.checksum()
							if seen.has(mark): continue
							seen[mark] = true
							dig(trial, path, start)
