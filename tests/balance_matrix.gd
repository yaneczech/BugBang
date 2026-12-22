extends SceneTree

var game
const ACTION_LIMIT := 1200

func _initialize() -> void:
	call_deferred("run")

func reset_board(first: int, left: Array, right: Array) -> void:
	game.phase = "battle"
	game.versus_bot = false
	game.opening_player = first
	game.active = first
	game.selected = first * 2
	game.points = game.MAX_AP
	game.round_number = 1
	game.aiming = false
	game.move_queue.clear()
	game.motion_left = 0.0
	game.control_score.fill(0)
	game.defending_units.fill(-1)
	game.attacked.fill(false)
	game.braced.fill(false)
	game.held.fill(-1)
	game.health.fill(game.MAX_HP)
	game.positions.assign([1, 0, 5, 6])
	game.kits.assign(left + right)

func settle_route() -> void:
	# Presentation time is immaterial here, but use the same legal move
	# execution for every queued step as in a local match.
	while not game.move_queue.is_empty():
		game.motion_left = 0.0
		game.move_unit(game.move_queue.pop_front())
	game.motion_left = 0.0
	for unit in range(4):
		game.movement[unit] = game.CELLS[game.positions[unit]]
		game.display_offset[unit] = Vector2.ZERO

func play(first: int, left: Array, right: Array) -> Dictionary:
	reset_board(first, left, right)
	var armed := [0, 0]
	var held_uses := [0, 0]
	var contested := [0, 0]
	var takeover := [0, 0]
	var turn_count := 0
	for action in range(ACTION_LIMIT):
		settle_route()
		if game.phase != "battle":
			var winner := -1
			var cause := "elimination"
			if game.control_score.max() == game.SCORE_TO_WIN:
				winner = game.control_score.find(game.SCORE_TO_WIN)
				cause = "points"
			elif game.team_health(0) == 0:
				winner = 1
			elif game.team_health(1) == 0:
				winner = 0
			return {
				"winner": winner, "cause": cause, "rounds": game.round_number, "turns": turn_count,
				"armed": armed, "holds": held_uses, "contested": contested, "takeovers": takeover,
				"score": game.control_score.duplicate(),
			}
		var choice: Vector3i = game.bot.choose(game)
		if choice.x >= 0:
			var before: Array = game.defending_units.duplicate()
			game.execute_bot_action(choice)
			settle_route()
			for index in range(2):
				if before[index] >= 0 and game.defending_units[index] < 0:
					takeover[index] += 1
			continue
		turn_count += 1
		for index in range(2):
			var cell: int = game.CONTROL_CELLS[index]
			var holder: int = game.occupant(cell)
			if holder >= 0 and holder / 2 == game.active:
				armed[index] += 1
			if game.defending_units[index] >= 0:
				if game.point_contested(cell, 1 - game.active):
					contested[index] += 1
				else:
					held_uses[index] += 1
		game.end_turn()
	return {
		"winner": -1, "cause": "limit", "rounds": game.round_number, "turns": turn_count,
		"armed": armed, "holds": held_uses, "contested": contested, "takeovers": takeover,
		"score": game.control_score.duplicate(),
	}

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	var lineup_names: Array = game.BOT_LINEUP_NAMES
	print(JSON.stringify({"lineups": lineup_names, "kits": game.BOT_LINEUPS, "prices": game.PRICES}))
	var incomplete := 0
	for left in range(game.BOT_LINEUPS.size()):
		for right in range(game.BOT_LINEUPS.size()):
			for first in range(2):
				var match_result := play(first, game.BOT_LINEUPS[left], game.BOT_LINEUPS[right])
				match_result.merge({"left": left, "right": right, "first": first})
				print(JSON.stringify(match_result))
				if match_result.winner < 0:
					incomplete += 1
	quit(1 if incomplete > 0 else 0)
