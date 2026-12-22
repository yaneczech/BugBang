extends SceneTree
## Only the damage of an explosion itself blows a beetle to pieces, and the mark changes no rule.
var bad := 0
func expect(ok: bool, what: String) -> void:
	if not ok: bad += 1; print("FAIL  ", what)
func board() -> Battle:
	var b := Battle.new()
	for q in range(-5, 6):
		for r in range(-5, 6): b.cells[Vector2i(q, r)] = {"t": "soil", "h": 0, "fire": 0, "bridge": false}
	b.versus = true; b.ap = 5; b.bang = Defs.BANG_MAX
	return b
func deaths(b: Battle) -> Dictionary:
	var found := {}
	for event in b.take_log(): if event.type == "die": found[event.id] = event.blast
	return found
func _init() -> void:
	for case in [["bombardier", "lob", 3, 1, true], ["bombardier", "bigbang", 3, 3, true], ["rhino", "horn", 1, 1, false], ["stag", "crush", 1, 3, false]]:
		var b := board()
		var hero := b.add_unit(case[0], Vector2i.ZERO)
		var prey := b.add_unit("scout", Vector2i(case[2], 0)); prey.team = BugUnit.ENEMY; prey.hp = case[3]
		b.take_log()
		expect(b.use_skill(hero, case[1], prey.pos) and not prey.alive, "%s kills" % case[1])
		var got := deaths(b)
		expect(got.has(prey.id) and (got[prey.id] == prey.pos) == case[4] and (got[prey.id] == Battle.NO_BLAST) != case[4], "%s marks the blast: %s" % [case[1], got])
	# Shoved by the explosion into a rock: killed by the rock, not by the blast.
	var b := board()
	var hero := b.add_unit("bombardier", Vector2i.ZERO)
	var prey := b.add_unit("scout", Vector2i(4, 0)); prey.team = BugUnit.ENEMY; prey.hp = 1
	b.add_unit("rock", Vector2i(5, 0)); b.take_log()
	b.use_skill(hero, "lob", Vector2i(3, 0))
	expect(not prey.alive and deaths(b).get(prey.id) == Battle.NO_BLAST, "a shove is no blast")
	expect(b.blast == Battle.NO_BLAST, "the mark is cleared")
	# A puffball and a tick blow up whoever stands next to them.
	for kind in ["puffball", "tick"]:
		b = board()
		var bomb := b.add_unit(kind, Vector2i(2, 0))
		var near := b.add_unit("scout", Vector2i(3, 0)); near.team = BugUnit.ENEMY; near.hp = 1
		b.take_log(); b.hurt(bomb, 9)
		expect(not near.alive and deaths(b).get(near.id) == Vector2i(2, 0), "%s blows up its neighbour" % kind)
	print("BLAST PASS" if bad == 0 else "BLAST FAILED")
	quit(bad)
