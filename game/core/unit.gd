class_name BugUnit
extends RefCounted

enum { PLAYER, ENEMY, PROP }

var id := 0
var kind := ""
var team := PLAYER
var owner := -1          # duel: which player a cocoon belongs to
var dazed := false       # duel: loses its attack next turn
var pos := Vector2i.ZERO
var hp := 1
var max_hp := 1
var dir := 0
var fly := false
var swim := false
var fixed := false
var heavy := false
var armor := 0
## Boss plating: hp cannot drop below `gate` this turn; `rage` counts broken plates.
var gate := 0
var rage := 0
var alive := true
var acted := false
var braced := false
var rooted := false
var shield := false
var free_steps := 0
var parts: Array = []
## {"kind": String, "dir": int, "at": Vector2i}; empty when idle or stunned.
var intent := {}

func clone() -> BugUnit:
	var u := BugUnit.new()
	u.id = id; u.kind = kind; u.team = team; u.pos = pos; u.hp = hp; u.max_hp = max_hp
	u.dir = dir; u.fly = fly; u.swim = swim; u.fixed = fixed; u.heavy = heavy; u.armor = armor
	u.alive = alive; u.acted = acted; u.braced = braced; u.rooted = rooted; u.shield = shield
	u.free_steps = free_steps
	u.gate = gate; u.rage = rage
	u.owner = owner; u.dazed = dazed
	u.parts = parts.duplicate()
	u.intent = intent.duplicate()
	return u

## Water does not hurt it.
func floats() -> bool: return swim or has("wax")

func has(part: String) -> bool:
	return part in parts

func title() -> String:
	if Defs.HEROES.has(kind): return Defs.HEROES[kind].name
	if Defs.ENEMIES.has(kind): return Defs.ENEMIES[kind].name
	return Defs.PROPS[kind].name
