extends SceneTree

var game
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func fixture(cells: Array, lineup: Array, against_bot: bool = false) -> void:
	game.phase = "battle"
	game.versus_bot = against_bot
	game.active = 0
	game.selected = 0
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
	game._process(0.7)
	game.refresh()

func play_cpu_turn() -> void:
	for step in range(120):
		if not game.bot_turn():
			return
		game._process(0.12)
	expect(false, "CPU must finish the turn")

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_process(false)

	expect(game.phase == "mode", "Launch should present both modes")
	game.perform(1)
	game.perform(2)
	expect(game.active == 1 and game.phase == "workshop", "Hotseat gives both players a workshop")
	game.toggle_pause()
	var saved_time: float = game.seconds_left
	game._process(20)
	expect(game.seconds_left == saved_time, "Pause freezes the workshop")
	game.toggle_pause()
	game._process(game.WORKSHOP_SECONDS)
	expect(game.phase == "battle", "The workshop confirms when time expires")

	game.phase = "mode"
	game.active = 0
	game.refresh()
	game.perform(0)
	game.pick_kit(0, 0)
	game.pick_kit(1, 5)
	expect(game.kits[1] == 2, "Over-budget equipment cannot be selected")
	game.pick_kit(1, 3)
	expect(game.kits[1] == 3, "An exactly 700-point lineup is legal")
	game.perform(3)
	game.perform(2)
	expect(game.bot_turn() and game.kits.slice(2) == [0, 3], "The solo workshop can give the opening turn to the CPU")
	play_cpu_turn()
	expect(game.round_number == 1 and game.active == 0, "Round one includes both sides, regardless of who opens")
	game.opening_player = 0

	var bridge: int = game.BRIDGE_POINT
	var tunnel: int = game.TUNNEL_POINT
	var pit: int = game.IMPACT_CELL
	fixture([1, 0, 5, 6], [0, 2, 0, 3], true)
	game.perform(3)
	game.perform(3)
	expect(game.bot_turn(), "Human inputs must not skip the CPU turn")
	play_cpu_turn()
	expect(game.positions.slice(2) == [bridge, tunnel], "CPU can split its team across both objectives")
	game.perform(3)
	expect(game.control_score == [0, 2], "CPU scores both holds after the opposing turn")
	play_cpu_turn()
	game.perform(3)
	expect(game.phase == "finished" and game.control_score == [0, 3], "Three points end the match")

	fixture([bridge, tunnel, 4, 10], [0, 3, 0, 3], true)
	game.perform(3)
	play_cpu_turn()
	expect(game.positions[0] == pit and game.health[0] == 4, "CPU uses the bridge drop")
	expect(game.positions[1] == 8 and game.held[3] == 1, "CPU can shove a tunnel holder off the point after seizing it")
	expect(game.control_score == [0, 0], "Dislodged holders cannot score")

	fixture([12, 9, 4, 2], [0, 3, 0, 5])
	game.brace_selected()
	expect(game.braced[0] and game.attacked[0], "Bracing consumes that beetle's attack")
	game.perform(3)
	game.switch_unit()
	game.perform(2)
	game.fire_spray(12)
	game._process(0.7)
	expect(game.health[0] == 5 and not game.braced[0], "A ranged hit strips brace")
	game.switch_unit()
	game.perform(2)
	game._process(0.7)
	expect(game.positions[0] == pit and game.defending_units[0] == -1, "The second beetle exploits a broken brace")

	fixture([bridge, 2, 4, tunnel], [0, 3, 0, 3])
	game.brace_selected()
	game.swap_friendly()
	game._process(0.6)
	expect(game.positions.slice(0, 2) == [2, bridge] and game.points == 3 and not game.braced[0],
		"Swapping allies costs AP and breaks the moving beetle's brace")

	fixture([bridge, tunnel, 4, 6], [0, 3, 0, 3])
	game.perform(3)
	game.perform(3)
	expect(game.control_score == [1, 0], "An adjacent enemy denies the bridge but the clear tunnel still scores")
	fixture([bridge, tunnel, 4, 6], [3, 3, 0, 3])
	game.held[0] = 2
	game.perform(3)
	game.perform(3)
	expect(game.control_score == [2, 0], "A grabbed enemy cannot contest a point")

	fixture([8, tunnel, 10, 11], [4, 0, 1, 2])
	game.perform(2)
	game.fire_spray(tunnel)
	game._process(0.7)
	expect(game.health == [7, 5, 6, 7] and game.points == 5, "Wide spray costs 2 AP and hits the first beetle harder")
	game.kits[0] = 5
	game.attacked[0] = false
	game.refresh()
	game.perform(2)
	game.fire_spray(tunnel)
	game._process(0.7)
	expect(game.health == [7, 3, 6, 7] and game.points == 2, "Narrow spray costs 3 AP and stops at the first beetle")

	fixture([8, 1, 10, 5], [6, 3, 0, 3])
	game.click_map(game.CELLS[10] - Vector2(0, 25))
	expect(game.positions[0] == 8 and game.health[2] == 7, "Left click on an enemy never launches an attack")
	game.click_map(game.CELLS[10] - Vector2(0, 25), true)
	game._process(0.7)
	expect(game.positions[0] == 9 and game.health[2] == 6 and game.points == 5,
		"The scout rushes through a free intermediate cell and bites for 2 AP")
	fixture([8, 9, 10, 5], [6, 3, 0, 3])
	game.click_map(game.CELLS[10] - Vector2(0, 25), true)
	expect(game.positions[0] == 8 and game.health[2] == 7, "The scout cannot rush through an ally")
	game.click_map(game.CELLS[9] - Vector2(0, 25))
	expect(game.selected == 1, "Left click selects an ally")
	game.points = 1
	game.click_map(game.CELLS[7], true)
	expect(game.positions[1] == 9, "Right click cannot move through a blocked route when the budget is insufficient")

	fixture([8, 1, tunnel, 5], [3, 0, 1, 2])
	game.click_map(game.CELLS[tunnel] - Vector2(0, 25), true)
	game._process(0.7)
	game.click_map(game.CELLS[10], true)
	game._process(0.7)
	expect(game.positions[0] == tunnel and game.positions[2] == 10 and game.points == 3 and game.held[0] == 2,
		"Right-clicking the forward landing tile shoves the captive and preserves clamp grip")

	fixture([10, 1, tunnel, 5], [2, 0, 1, 2])
	game.click_map(game.CELLS[tunnel] - Vector2(0, 25), true)
	game._process(0.7)
	game.click_map(game.CELLS[8], true)
	game._process(0.7)
	expect(game.positions[0] == tunnel and game.positions[2] == 8 and game.points == 3 and game.held[0] == -1,
		"Forward shove works from the other side and releases basic jaws")

	fixture([8, 10, tunnel, 5], [3, 0, 1, 2])
	game.click_map(game.CELLS[tunnel] - Vector2(0, 25), true)
	game._process(0.7)
	game.click_map(game.CELLS[10], true)
	expect(game.positions[2] == tunnel and game.points == 5, "An occupied forward tile blocks the shove")
	game.click_map(game.CELLS[7], true)
	game._process(0.7)
	expect(game.positions[0] == 7 and game.positions[2] == 8 and game.points == 4,
		"A blocked shove still leaves the backward pull available")

	if failures == 0:
		print("Bug Bang playtest smoke checks passed")
	quit(0 if failures == 0 else 1)
