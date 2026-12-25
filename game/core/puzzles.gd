class_name Puzzles
## Riddles for one turn. The boards were drawn at random by source/mine_puzzles.gd and
## picked by hand; tests/puzzle_test.gd proves that each one can be solved for its `par`.

const LIST := PuzzleBook.LIST
const TIERS := [["Jedna rána", "Jeden brouk, jeden útok."], ["S fíglem", "Jeden brouk, ale nejbližší tah nestačí."], ["Ve dvou", "Dva brouci, každý útočí jednou."]]
const GROUND := {"d": "dirt", "w": "water", "m": "moss", "b": "burrow", "s": "sap", "i": "ice"}

static func make(index: int) -> Battle:
	var riddle: Dictionary = LIST[index]
	var b := Battle.new()
	for word in riddle.cells.split(" "):
		var bits: PackedStringArray = word.split(",")
		b.cells[Vector2i(int(bits[0]), int(bits[1]))] = {"h": int(bits[2]), "t": GROUND[bits[3]], "fire": 0, "bridge": false}
	for word in riddle.units.split(" "):
		var bits: PackedStringArray = word.split(",")
		b.add_unit(bits[0], Vector2i(int(bits[1]), int(bits[2])))
	b.puzzle = true
	b.last_turn = 1
	b.ap = riddle.ap
	b.bang = riddle.bang
	# Everybody looks towards the middle of the board.
	for unit in b.units:
		if unit.pos != Vector2i.ZERO: unit.dir = Hex.toward(unit.pos, Vector2i.ZERO)
	return b
