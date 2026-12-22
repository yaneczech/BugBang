extends SceneTree

var game
var failures := 0
const Opponent = preload("res://bot_opponent.gd")

func _initialize() -> void:
	call_deferred("run")

func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func fixture(cells: Array, lineup: Array) -> void:
	game.phase = "battle"
	game.versus_bot = true
	game.active = 1
	game.selected = 2
	game.points = game.MAX_AP
	game.aiming = false
	game.control_score.fill(0)
	game.defending_units.fill(-1)
	game.attacked.fill(false)
	game.braced.fill(false)
	game.held.fill(-1)
	game.health.fill(game.MAX_HP)
	game.positions.assign(cells)
	game.kits.assign(lineup)
	game.bot_delay = 0.0
	game.update_presentation(1.0)

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_process(false)

	game.perform(0)
	expect(game.kits.slice(2) == [0, 3], "First solo match has the standard lineup")
	var seen := {}
	for index in range(game.BOT_LINEUPS.size()):
		var pair: Array = game.kits.slice(2)
		expect(game.PRICES[pair[0]] + game.PRICES[pair[1]] <= game.BUDGET, "Each CPU lineup respects the budget")
		seen[str(pair)] = true
		game.cycle_bot_lineup()
	expect(seen.size() == game.BOT_LINEUPS.size(), "Workshop cycles through distinct lineups")
	game.perform(2)
	game.choose_mode(true)
	expect(game.kits.slice(2) != [0, 3], "The next solo match selects the next lineup by default")

	fixture([10, 11, 9, 2], [1, 3, 4, 6])
	var choice: Vector3i = game.bot.choose(game)
	expect(choice == Vector3i(2, Opponent.Action.SPRAY, 10), "The wide kit picks a clear shot hitting two opponents")
	game.update_bot(0.2)
	expect(game.health.slice(0, 2) == [5, 6], "CPU wide spray uses the actual attack rules")
	expect(game.strike_kind == "spray" and game.action_progress() == 0.0, "A CPU spray starts its windup before contact")
	game.update_presentation(0.25)
	expect(game.action_progress() < game.strike_at, "The victims retain their pre-hit pose until the contact beat")

	fixture([10, 1, 8, 9], [1, 3, 5, 6])
	expect(game.bot.spray_priority(game, 2, 8, 9) == 0, "Narrow spray is rejected if the first target is a friend")
	game.health[3] = 0
	game.health[0] = 2
	game.defending_units[0] = 0
	choice = game.bot.choose(game)
	expect(choice == Vector3i(2, Opponent.Action.SPRAY, 9), "Narrow spray sees an exposed target two cells away")

	fixture([9, 1, 11, 5], [1, 3, 6, 4])
	game.defending_units[1] = 0
	choice = game.bot.choose(game)
	expect(choice == Vector3i(2, Opponent.Action.ATTACK, 0), "CPU scout sees the tunnel holder beyond an empty cell")
	game.update_bot(0.2)
	expect(game.positions[2] == 10 and game.health[0] == 6 and game.strike_kind == "scout",
		"Scout rushes up and bites using the same AP and damage as the player")

	if failures == 0:
		print("Bug Bang CPU lineup and combat animation checks passed")
	quit(0 if failures == 0 else 1)
