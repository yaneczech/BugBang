extends SceneTree

var game
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func settle() -> void:
	game._process(0.7)

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_process(false)

	game.perform(2)
	expect(game.lesson == 0 and game.buttons[3].disabled, "Training opens with an unclaimed objective")
	game.click_map(game.CELLS[game.TUNNEL_POINT], true)
	settle()
	expect(game.control_score[0] == 0, "Entering the point does not score immediately")
	game.perform(3)
	settle()
	expect(game.lesson_result == 1 and game.control_score[0] == 1, "The exercise uses normal end-turn scoring")
	game.perform(2)

	game.click_map(game.CELLS[game.BRIDGE_POINT] - Vector2(0, 25), true)
	settle()
	expect(game.lesson_result == 1 and game.positions[2] == game.IMPACT_CELL, "The T horn exercise executes the normal throw")
	game.perform(2)

	game.click_map(game.CELLS[game.TUNNEL_POINT] - Vector2(0, 25), true)
	settle()
	expect(game.held[0] == 2 and game.lesson_result == 0, "A grip alone does not complete the drag exercise")
	game.click_map(game.CELLS[7], true)
	settle()
	expect(game.lesson_result == 1 and game.positions[2] == 8, "Dragging the holder completes the tunnel exercise")
	game.perform(2)

	game.click_map(game.CELLS[9] - Vector2(0, 25), true)
	expect(game.aiming and game.health[2] == game.MAX_HP, "A right click previews spray before firing")
	game.click_map(game.CELLS[9] - Vector2(0, 25), true)
	expect(not game.aiming and game.health[2] == game.MAX_HP, "A second right click cancels the preview")
	game.click_map(game.CELLS[9] - Vector2(0, 25), true)
	game.click_map(game.CELLS[9] - Vector2(0, 25))
	settle()
	expect(game.lesson_result == -1, "Hitting a teammate fails the exercise")
	game.perform(3)
	expect(game.lesson_result == 0 and game.health[1] == game.MAX_HP, "A retry restores the initial setup")
	game.click_map(game.CELLS[10] - Vector2(0, 25))
	game.click_map(game.CELLS[11], true)
	settle()
	game.click_map(game.CELLS[8] - Vector2(0, 25))
	game.perform(2)
	game.click_map(game.CELLS[9] - Vector2(0, 25))
	settle()
	expect(game.lesson_result == 1 and game.health[1] == game.MAX_HP, "Moving the teammate clears friendly fire")
	if failures == 0:
		print("Bug Bang training smoke checks passed")
	quit(0 if failures == 0 else 1)
