extends Node2D

const BeetleRenderer = preload("res://beetle_renderer.gd")
const BotOpponent = preload("res://bot_opponent.gd")
const BoardTheme = preload("res://bug_bang_theme.gd")

const Training = preload("res://training.gd")

const BOT_LINEUPS := [
	[0, 3], [6, 5], [1, 4], [4, 2], [0, 6], [5, 3],
]
const BOT_LINEUP_NAMES := [
	"Tlak na oba body", "Výpad a přesný výstřik", "Vytlačení a široký výstřik",
	"Výstřik a odtažení", "Lávka a rychlý výpad", "Přesný výstřik a sevření",
]

const WORKSHOP_SECONDS := 30.0
const MAX_HP := 7
const MAX_AP := 7
const SPRAY_COST := 3
const WIDE_SPRAY_COST := 2
const BRACE_COST := 2
const SWAP_COST := 2
const SHOVE_GRIP_COST := 2
const WIDE_SPRAY := 4
const NARROW_SPRAY := 5
const SCOUT := 6
const ALLY_RISK := Color("#ff906e")
const SPRAY_COLOR := Color("#d9f38d")
const BUDGET := 700
const PRICES := [400, 350, 250, 300, 290, 325, 260]
const KITS := ["Nosorožík · pruhované T", "Nosorožík · nízká patka", "Roháč · přirozená kusadla", "Roháč · svěrné čelisti", "Prskavec · široký výstřik", "Prskavec · úzký výstřik", "Svižník · výpad"]
const KIT_ROLES := ["Shazuje z lávky", "Vytlačuje i v tunelu", "Chytí a jednou přesune", "Drží i po přesunu",
	"Dva cíle · 2 a 1 poškození", "Dostřel tři pole · 2 poškození", "Přiběhne a kousne v jedné akci"]
const TUNNEL_POINT := 9
const BRIDGE_POINT := 12
const CONTROL_CELLS := [BRIDGE_POINT, TUNNEL_POINT]
const SCORE_TO_WIN := 3
const IMPACT_CELL := 3
const ACTION_KEYS := [KEY_A, KEY_S, KEY_D, KEY_F]
const NUMBER_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4]
const UPPER := [0, 1, 2, BRIDGE_POINT, 4, 5, 6]
const PIT_EXITS := [2, 4]
const LOWER := [0, 7, 8, 9, 10, 11, 6]
const CELLS := [
	Vector2(112, 325), Vector2(247, 301), Vector2(390, 301),
	Vector2(540, 412), Vector2(690, 301), Vector2(833, 301), Vector2(968, 325),
	Vector2(207, 539), Vector2(373, 539), Vector2(540, 539),
	Vector2(707, 539), Vector2(873, 539), Vector2(540, 301),
]
const TEAM := [Color("#ffc547"), Color("#63e1d7")]
const INK := Color("#131e21")
const PAPER := Color("#f0e2c6")

var phase := "mode"
var versus_bot := false
var opening_player := 0
var lesson := -1
var lesson_result := 0
var practice_reply := 0.0
var paused := false
var bot := BotOpponent.new()
var bot_delay := 0.0
var bot_lineup_index := 0
var active := 0
var selected := 0
var kits: Array[int] = [0, 2, 1, 3]
var positions: Array[int] = [1, 0, 5, 6]
var facing: Array[int] = [1, 1, -1, -1]
var health: Array[int] = [MAX_HP, MAX_HP, MAX_HP, MAX_HP]
var held: Array[int] = [-1, -1, -1, -1]
var movement: Array[Vector2] = []
var seconds_left := WORKSHOP_SECONDS
var round_number := 1
var control_score: Array[int] = [0, 0]
var defending_units: Array[int] = [-1, -1]
var attacked: Array[bool] = [false, false, false, false]
var braced: Array[bool] = [false, false, false, false]
var points := MAX_AP
var notice := ""

var renderer := BeetleRenderer.new()
var motion_start: Array[Vector2] = []
var display_offset: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var gait: Array[float] = [0.0, 0.0, 0.0, 0.0]
var stride: Array[float] = [0.0, 0.0, 0.0, 0.0]
var jaw_opening: Array[float] = [0.26, 0.26, 0.26, 0.26]
var pose_cache: Array[Array] = [[], [], [], []]
var motion_left := 0.0
var motion_duration := 0.0
var walking_unit := -1
var biting_unit := -1
var dragger := -1
var dragged := -1
var shoving_grip := false
var falling_unit := -1
var swapping_unit := -1
var swapping_partner := -1
var fall_direction := 1
var hovered_cell := -1
var move_queue: Array[int] = []
var aiming := false
var spray_from := Vector2.ZERO
var spray_to := Vector2.ZERO
var spray_wide := false
var strike_actor := -1
var strike_targets: Array[int] = []
var strike_health: Array[int] = []
var strike_contact: Array[Vector2] = []
var strike_at := 0.0
var strike_kind := ""

var skin := BoardTheme.create()
var earth_marks: Array[Vector3] = []
var roots: Array[Vector3] = []
var sky: Texture2D
var hud: Label
var detail: Label
var status: Label
var switch_button: Button
var brace_button: Button
var swap_button: Button
var pause_button: Button
var retry_button: Button
var bot_lineup_button: Button
var buttons: Array[Button] = []
var lineup_buttons: Array[Button] = []

func _ready() -> void:
	add_child(renderer)
	if ResourceLoader.exists("res://art/garden_sky.jpg"):
		sky = load("res://art/garden_sky.jpg")
	var grain := RandomNumberGenerator.new()
	grain.seed = 8711
	for index in range(410):
		earth_marks.append(Vector3(grain.randf_range(3, 1077), grain.randf_range(329, 577), grain.randf()))
	for index in range(132):
		roots.append(Vector3(grain.randf_range(4, 1076), grain.randf_range(4, 18), grain.randf()))
	for cell in positions:
		movement.append(CELLS[cell])
	hud = make_label(Vector2(33, 24), 22)
	detail = make_label(Vector2(33, 68), 16)
	status = make_label(Vector2(33, 595), 16)
	switch_button = make_button(Vector2(823, 26), Vector2(224, 36))
	switch_button.pressed.connect(switch_unit)
	brace_button = make_button(Vector2(823, 70), Vector2(224, 29))
	brace_button.pressed.connect(brace_selected)
	brace_button.tooltip_text = "Místo útoku se zapřeš. První zásah zruší oporu a ubere HP, ale brouka nepřesune ani nesevře."
	swap_button = make_button(Vector2(577, 70), Vector2(231, 29))
	swap_button.pressed.connect(swap_friendly)
	swap_button.tooltip_text = "Vymění pozice se sousedním spojencem. Oba musí být volní."
	pause_button = make_button(Vector2(752, 26), Vector2(59, 36))
	pause_button.text = "Ⅱ"
	pause_button.tooltip_text = "Pauza · Esc"
	pause_button.pressed.connect(toggle_pause)
	retry_button = make_button(Vector2(577, 70), Vector2(231, 29))
	retry_button.text = "R  Zopakovat situaci"
	retry_button.pressed.connect(retry_lesson)
	bot_lineup_button = make_button(Vector2(823, 26), Vector2(224, 36))
	bot_lineup_button.text = "Další sestava počítače"
	bot_lineup_button.pressed.connect(cycle_bot_lineup)
	for index in range(4):
		var button := make_button(Vector2(33 + index * 257, 638), Vector2(243, 44))
		button.pressed.connect(perform.bind(index))
		buttons.append(button)
	for slot in range(2):
		for kit in range(KITS.size()):
			var option := make_button(Vector2(60 + slot * 510, 305 + kit * 35), Vector2(450, 30))
			option.text = kit_label(kit)
			option.tooltip_text = KIT_ROLES[kit]
			option.add_theme_font_size_override("font_size", 15)
			option.alignment = HORIZONTAL_ALIGNMENT_LEFT
			option.pressed.connect(pick_kit.bind(slot, kit))
			lineup_buttons.append(option)
	refresh()

func make_button(at: Vector2, dimensions: Vector2) -> Button:
	var button := Button.new()
	button.position = at
	button.size = dimensions
	button.focus_mode = Control.FOCUS_NONE
	button.theme = skin
	button.add_theme_font_size_override("font_size", 16)
	add_child(button)
	return button

func make_label(at: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.position = at
	label.theme = skin
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.modulate = PAPER
	add_child(label)
	return label

func _process(delta: float) -> void:
	if paused:
		return
	if phase == "workshop":
		seconds_left = maxf(0.0, seconds_left - delta)
		if seconds_left == 0:
			lock_choice()
		else:
			refresh()
	update_presentation(delta)
	update_bot(delta)
	update_training(delta)
	update_hint()
	queue_redraw()

func bot_turn() -> bool:
	return phase == "battle" and versus_bot and active == 1

func update_bot(delta: float) -> void:
	if not bot_turn() or motion_left > 0.0:
		return
	bot_delay -= delta
	if bot_delay > 0.0:
		return
	var choice := bot.choose(self)
	if choice.x >= 0:
		execute_bot_action(choice)
		bot_delay = 0.19
	else:
		end_turn()
	refresh()

func execute_bot_action(choice: Vector3i) -> void:
	selected = choice.x
	match choice.y:
		BotOpponent.Action.MOVE:
			start_route(choice.z)
		BotOpponent.Action.ATTACK:
			use_ability(choice.z)
		BotOpponent.Action.SPRAY:
			aiming = true
			fire_spray(choice.z)
		BotOpponent.Action.ESCAPE:
			use_ability()
		BotOpponent.Action.BRACE:
			apply_brace()
		BotOpponent.Action.SHOVE_GRIP:
			shove_captive()

func training_locked() -> bool:
	return lesson >= 0 and (active == 1 or lesson_result != 0)

func start_lesson(index: int) -> void:
	lesson = index
	lesson_result = 0
	practice_reply = 0.0
	phase = "battle"
	active = 0
	selected = 0
	versus_bot = false
	round_number = 1
	opening_player = 0
	points = MAX_AP
	aiming = false
	hovered_cell = -1
	motion_left = 0.0
	strike_actor = -1
	move_queue.clear()
	var setup: Dictionary = Training.LESSONS[index]
	kits.assign(setup.kits)
	positions.assign(setup.cells)
	facing.assign([1, 1, -1, -1])
	health.fill(MAX_HP)
	held.fill(-1)
	attacked.fill(false)
	braced.fill(false)
	control_score.fill(0)
	defending_units.fill(-1)
	for unit in range(4):
		movement[unit] = CELLS[positions[unit]]
		display_offset[unit] = Vector2.ZERO
	notice = Training.objective(self)
	refresh()

func update_training(delta: float) -> void:
	if lesson < 0 or lesson_result != 0 or motion_left > 0.0:
		return
	if active == 1:
		practice_reply -= delta
		if practice_reply > 0.0:
			return
		end_turn()
		refresh()
	var result := Training.result(self)
	if result != 0:
		lesson_result = result
		refresh()

func retry_lesson() -> void:
	if lesson >= 0 and not paused and motion_left == 0.0:
		start_lesson(lesson)

func advance_lesson() -> void:
	if lesson + 1 == Training.LESSONS.size():
		get_tree().reload_current_scene()
	else:
		start_lesson(lesson + 1)

func choose_mode(single_player: bool) -> void:
	versus_bot = single_player
	if versus_bot:
		bot_lineup_index = int(get_tree().get_meta("next_cpu_lineup", 0))
		select_bot_lineup()
	phase = "workshop"
	seconds_left = WORKSHOP_SECONDS
	refresh()

func select_bot_lineup() -> void:
	var pair: Array = BOT_LINEUPS[bot_lineup_index]
	kits[2] = pair[0]
	kits[3] = pair[1]

func cycle_bot_lineup() -> void:
	if phase != "workshop" or paused or not versus_bot:
		return
	bot_lineup_index = (bot_lineup_index + 1) % BOT_LINEUPS.size()
	select_bot_lineup()
	refresh()

func play_motion(duration: float, walker: int = -1, biter: int = -1, captive: int = -1) -> void:
	motion_start.assign(movement)
	motion_duration = duration
	motion_left = duration
	walking_unit = walker
	biting_unit = biter
	dragger = walker if captive >= 0 else -1
	dragged = captive
	shoving_grip = false
	falling_unit = -1
	swapping_unit = -1
	swapping_partner = -1
	strike_actor = -1
	strike_targets.clear()

func play_strike(kind: String, targets: Array[int], duration: float, impact: float,
		walker: int = -1, biter: int = -1) -> void:
	play_motion(duration, walker, biter)
	strike_actor = selected
	strike_kind = kind
	strike_at = impact
	strike_targets.assign(targets)
	strike_health.assign(health)
	strike_contact.clear()
	for target in targets:
		strike_contact.append(motion_start[target] + display_offset[target] - Vector2(0, 25))

func action_progress() -> float:
	return 1.0 - motion_left / motion_duration if motion_left > 0.0 else 1.0

func update_presentation(delta: float) -> void:
	var was_moving := motion_left > 0.0
	motion_left = maxf(0.0, motion_left - delta)
	var progress := 1.0 - motion_left / motion_duration if was_moving else 1.0
	var striking := was_moving and strike_actor >= 0
	for unit in range(4):
		var destination: Vector2 = CELLS[positions[unit]]
		var travel := destination - movement[unit]
		if was_moving:
			var travel_progress := progress
			if striking and unit in strike_targets:
				travel_progress = smoothstep(strike_at, 1.0, progress)
			elif striking and unit == strike_actor and strike_kind == "scout":
				travel_progress = smoothstep(0.08, strike_at, progress)
			movement[unit] = motion_start[unit].lerp(destination, travel_progress)
			if unit == falling_unit:
				movement[unit].x += sin(travel_progress * PI) * 55.0 * fall_direction
				movement[unit].y -= sin(travel_progress * TAU) * 21.0
			if unit == swapping_unit or unit == swapping_partner:
				movement[unit].y += sin(progress * PI) * (-11.0 if unit == swapping_unit else 7.0)
		else:
			movement[unit] = destination
		var step_distance := travel.length() if was_moving else 0.0
		if was_moving:
			step_distance = motion_start[unit].distance_to(destination) * minf(delta / motion_duration, 1.0)
		var is_walking := was_moving and unit in [walking_unit, swapping_partner] and step_distance > 0.0
		if is_walking:
			gait[unit] += step_distance * TAU / 49.0
		stride[unit] = move_toward(stride[unit], 1.0 if is_walking else 0.0, delta * 13.0)

		var partner := held[unit] if held[unit] >= 0 else grabbed_by(unit)
		if was_moving and dragged >= 0 and unit in [dragger, dragged]:
			partner = dragged if unit == dragger else dragger
		var contact := Vector2.ZERO
		if partner >= 0:
			# Close the gap between the two standing positions while the grip is shown.
			var separation := movement[partner] - movement[unit]
			var reach := 40.0 if unit == dragger or held[unit] >= 0 else 36.0
			contact = separation.normalized() * minf(reach, separation.length() * 0.29)
		if unit == biting_unit and was_moving:
			contact *= smoothstep(0.02, 0.62, progress)
		var tilt := 0.0
		if striking and unit == strike_actor:
			var windup := sin(PI * clampf(progress / strike_at, 0.0, 1.0))
			var hit := 1.0 - smoothstep(strike_at, 0.95, progress)
			hit *= smoothstep(strike_at * 0.55, strike_at, progress)
			if strike_kind == "spray":
				contact += Vector2(facing[unit] * (hit * 11.0 - windup * 6.0), -hit * 3.0)
				tilt = windup * 0.13 - hit * 0.18
			else:
				var reach := 22.0 if strike_kind == "grapple" else 42.0
				contact += Vector2(facing[unit] * (hit * reach - windup * 10.0), -hit * 9.0)
				tilt = windup * 0.23 - hit * 0.24
				if strike_kind == "horn" and kits[unit] == 0:
					tilt = -windup * 0.21 + hit * 0.31
		elif striking and unit in strike_targets and progress >= strike_at:
			var shock := (progress - strike_at) / (1.0 - strike_at)
			var direction := -facing[strike_actor] if strike_kind == "spray" else facing[strike_actor]
			contact += Vector2(direction * sin(shock * TAU) * (1.0 - shock) * 18.0, -sin(shock * PI) * 10.0)
			tilt = -facing[unit] * direction * (sin(shock * PI) * 0.53 if unit == falling_unit else sin(shock * TAU) * 0.28)
		display_offset[unit] = display_offset[unit].move_toward(contact, delta * (460.0 if striking else 210.0))

		var mouth := 0.045 if held[unit] >= 0 or (was_moving and unit == dragger) else 0.27
		if was_moving and unit == biting_unit:
			mouth = lerpf(0.26, 0.74, smoothstep(0.0, 0.46, progress)) if progress < 0.46 \
				else lerpf(0.74, 0.035, smoothstep(0.46, 0.79, progress))
		jaw_opening[unit] = move_toward(jaw_opening[unit], mouth, delta * 11.0)
		if phase == "workshop" and unit / 2 != active:
			continue
		var backward := -1.0 if was_moving and unit == dragger and not shoving_grip else 1.0
		var dragging := was_moving and unit == dragger
		var pose: Array = [kits[unit], gait[unit], stride[unit], backward, dragging, jaw_opening[unit], tilt]
		if pose != pose_cache[unit]:
			pose_cache[unit] = pose
			renderer.pose(unit, kits[unit], gait[unit], stride[unit], backward, dragging, jaw_opening[unit], tilt)
	if was_moving and motion_left == 0.0:
		if not move_queue.is_empty():
			var next_cell: int = move_queue.pop_front()
			move_unit(next_cell)
		refresh()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var next_hover := cell_at(get_local_mouse_position())
		if next_hover != hovered_cell:
			hovered_cell = next_hover
			if phase == "battle" and motion_left == 0.0:
				refresh()
		update_cursor()
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			var command: bool = event.button_index == MOUSE_BUTTON_RIGHT or event.ctrl_pressed
			click_map(get_local_mouse_position(), command)

func update_cursor() -> void:
	var shape := Input.CURSOR_ARROW
	if phase == "battle" and not paused and not bot_turn() and not training_locked() and motion_left == 0.0:
		var unit := occupant(hovered_cell)
		if aiming and spray_direction_for(hovered_cell) >= 0:
			shape = Input.CURSOR_CROSS
		elif unit >= 0 and unit / 2 == active:
			shape = Input.CURSOR_POINTING_HAND
		elif can_aim_grip(hovered_cell):
			shape = Input.CURSOR_MOVE
		elif can_attack(unit) or can_aim_at_enemy(unit):
			shape = Input.CURSOR_CROSS
		elif hovered_cell >= 0 and unit < 0 and reachable().has(hovered_cell):
			shape = Input.CURSOR_MOVE
	Input.set_default_cursor_shape(shape)

func can_aim_at_enemy(unit: int) -> bool:
	return is_sprayer(selected) and unit >= 0 and unit / 2 != active and can_spray() \
		and spray_direction_for(positions[unit]) >= 0

func cell_at(cursor: Vector2) -> int:
	var closest := -1
	var best := INF
	for index in range(CELLS.size()):
		var unit := occupant(index)
		var at: Vector2 = CELLS[index] if unit < 0 else movement[unit] + display_offset[unit]
		var hitbox := Rect2(at + Vector2(-56, -76 if unit >= 0 else -16), Vector2(112, 90 if unit >= 0 else 34))
		if phase == "battle" and hitbox.has_point(cursor):
			var distance := cursor.distance_squared_to(at - Vector2(0, 28 if unit >= 0 else 0))
			if distance < best:
				best = distance
				closest = index
	return closest

func click_map(cursor: Vector2, command: bool = false) -> void:
	if paused or training_locked():
		return
	if phase == "workshop" and not command:
		for slot in range(2):
			if Rect2(60 + slot * 510, 143, 450, 151).has_point(cursor):
				perform(slot)
		return
	if phase != "battle" or motion_left > 0.0 or bot_turn():
		return
	var cell := cell_at(cursor)
	hovered_cell = cell
	if aiming:
		if command:
			aiming = false
		elif cell >= 0:
			var direction_cell := spray_direction_for(cell)
			if direction_cell >= 0:
				fire_spray(direction_cell)
		refresh()
		return
	if cell < 0:
		return
	var unit := occupant(cell)
	if not command:
		if unit >= 0 and unit / 2 == active:
			selected = unit
	elif can_aim_grip(cell):
		shove_captive()
	elif unit < 0:
		start_route(cell)
	elif can_attack(unit):
		use_ability(unit)
	elif can_aim_at_enemy(unit):
		aiming = true
	refresh()

func fullscreen() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]

func toggle_fullscreen() -> void:
	get_window().mode = Window.MODE_WINDOWED if fullscreen() else Window.MODE_FULLSCREEN
	refresh()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	match event.physical_keycode:
		KEY_F11:
			toggle_fullscreen()
			return
		KEY_R:
			retry_lesson()
			return
		KEY_V:
			swap_friendly()
			return
		KEY_G:
			brace_selected()
			return
		KEY_ESCAPE:
			if aiming and not paused:
				aiming = false
				refresh()
			else:
				toggle_pause()
			return
		KEY_TAB:
			switch_unit()
			return
		KEY_ENTER, KEY_KP_ENTER:
			if paused:
				toggle_pause()
				return
			if lesson_result > 0:
				perform(2)
			else:
				perform(2 if phase == "workshop" else (0 if phase in ["mode", "finished"] else 3))
			return
	var action := ACTION_KEYS.find(event.physical_keycode)
	if action < 0:
		action = NUMBER_KEYS.find(event.physical_keycode)
	if action >= 0:
		perform(action)

func options(from_cell: int) -> Array[int]:
	var result: Array[int] = []
	if from_cell == IMPACT_CELL:
		result.assign(PIT_EXITS)
		return result
	for path in [UPPER, LOWER]:
		var index: int = path.find(from_cell)
		if index >= 0:
			if index > 0:
				result.append(path[index - 1])
			if index + 1 < path.size():
				result.append(path[index + 1])
	return result

func occupant(cell: int) -> int:
	for unit in range(4):
		if positions[unit] == cell and health[unit] > 0:
			return unit
	return -1

func grabbed_by(unit: int) -> int:
	return held.find(unit)

func switch_unit() -> void:
	if phase == "battle" and not paused and not training_locked() and not bot_turn() and motion_left == 0.0 and health[selected ^ 1] > 0:
		selected ^= 1
		aiming = false
		refresh()

func pick_kit(slot: int, kit: int) -> void:
	if phase != "workshop":
		return
	var unit := active * 2 + slot
	if PRICES[kit] + PRICES[kits[unit ^ 1]] <= BUDGET:
		kits[unit] = kit
		refresh()

func switch_kit(slot: int) -> void:
	var unit := active * 2 + slot
	var current := kits[unit]
	var companion_price: int = PRICES[kits[unit ^ 1]]
	for step in range(1, KITS.size()):
		var candidate := (current + step) % KITS.size()
		if PRICES[candidate] + companion_price <= BUDGET:
			kits[unit] = candidate
			return

func lock_choice() -> void:
	if active == 0 and not versus_bot:
		active = 1
		seconds_left = WORKSHOP_SECONDS
	else:
		if versus_bot:
			get_tree().set_meta("next_cpu_lineup", (bot_lineup_index + 1) % BOT_LINEUPS.size())
		active = opening_player
		selected = active * 2
		phase = "battle"
		bot_delay = 0.35
		notice = "Počítač zahajuje." if bot_turn() else "Udrž bod přes soupeřův tah. Sousední volný soupeř bodování zablokuje."
	refresh()

func reachable(fighter: int = -1) -> Dictionary:
	var unit := selected if fighter < 0 else fighter
	var routes := {}
	if points == 0 or grabbed_by(unit) >= 0:
		return routes
	var start := positions[unit]
	var max_steps := 1 if held[unit] >= 0 or start == IMPACT_CELL else points
	var visited := {start: true}
	var frontier: Array[int] = [start]
	while not frontier.is_empty():
		var from: int = frontier.pop_front()
		var route: Array = routes.get(from, [])
		if route.size() == max_steps:
			continue
		for cell in options(from):
			if visited.has(cell) or occupant(cell) >= 0:
				continue
			visited[cell] = true
			routes[cell] = route + [cell]
			frontier.append(cell)
	return routes

func start_route(destination: int) -> void:
	var route: Array = reachable().get(destination, [])
	if route.is_empty():
		return
	move_queue.assign(route)
	var step: int = move_queue.pop_front()
	move_unit(step)

func move_unit(destination: int) -> void:
	if points == 0 or occupant(destination) >= 0 or grabbed_by(selected) >= 0 or destination not in options(positions[selected]):
		return
	var origin := positions[selected]
	var captive := held[selected]
	positions[selected] = destination
	braced[selected] = false
	points -= 1
	check_control_hold()
	if captive < 0:
		face_toward(selected, destination, origin)
		notice = "Výlez z jámy za 1 AB." if origin == IMPACT_CELL else "Přesun za 1 AB."
		play_motion(0.42, selected)
		return
	positions[captive] = origin
	check_control_hold()
	face_toward(selected, origin, destination)
	play_motion(0.61, selected, -1, captive)
	notice = "Roháč ustoupil a odtáhl soupeře o jedno pole."
	if kits[selected] == 2:
		held[selected] = -1
		notice += " Kusadla povolila."

func grip_destination(fighter: int, captive: int) -> int:
	if captive < 0:
		return -1
	var origin := positions[fighter]
	var target := positions[captive]
	for path in [UPPER, LOWER]:
		var start: int = path.find(origin)
		var adjacent: int = path.find(target)
		if start < 0 or adjacent < 0 or absi(adjacent - start) != 1:
			continue
		var beyond := adjacent + (adjacent - start)
		if beyond >= 0 and beyond < path.size():
			var cell: int = path[beyond]
			if occupant(cell) < 0:
				return cell
	return -1

func can_aim_grip(cell: int) -> bool:
	var captive := held[selected]
	var destination := grip_destination(selected, captive)
	return points >= SHOVE_GRIP_COST and destination >= 0 and cell in [positions[captive], destination]

func shove_captive() -> void:
	var captive := held[selected]
	var destination := grip_destination(selected, captive)
	if points < SHOVE_GRIP_COST or destination < 0:
		return
	var origin := positions[selected]
	var contact := positions[captive]
	positions[selected] = contact
	positions[captive] = destination
	points -= SHOVE_GRIP_COST
	face_toward(selected, contact, origin)
	check_control_hold()
	play_motion(0.57, selected, -1, captive)
	shoving_grip = true
	notice = "Roháč přetlačil soupeře o jedno pole."
	if kits[selected] == 2:
		held[selected] = -1
		notice += " Kusadla povolila."

func face_toward(unit: int, target: int, origin: int) -> void:
	facing[unit] = signi(int(CELLS[target].x - CELLS[origin].x))

func is_sprayer(unit: int) -> bool:
	return kits[unit] in [WIDE_SPRAY, NARROW_SPRAY]

func scout_approach(fighter: int, enemy: int) -> int:
	var origin := positions[fighter]
	var target := positions[enemy]
	for path in [UPPER, LOWER]:
		var start: int = path.find(origin)
		var end: int = path.find(target)
		if start >= 0 and end >= 0 and absi(end - start) == 2:
			var middle: int = path[start + signi(end - start)]
			if occupant(middle) < 0:
				return middle
	return -1

func can_attack(unit: int, fighter: int = -1) -> bool:
	var attacker := selected if fighter < 0 else fighter
	if attacked[attacker] or points < 2 or unit < 0 or unit / 2 == active or health[unit] == 0:
		return false
	if is_sprayer(attacker) or positions[attacker] == IMPACT_CELL or grabbed_by(attacker) >= 0 or held[attacker] >= 0:
		return false
	var adjacent := positions[unit] in options(positions[attacker])
	match kits[attacker]:
		SCOUT:
			return adjacent or scout_approach(attacker, unit) >= 0
		2, 3:
			return adjacent and grabbed_by(unit) < 0 and held[unit] < 0
	return adjacent

func attack_target() -> int:
	var origin := positions[selected]
	var best := -1
	for unit in range(4):
		if not can_attack(unit):
			continue
		if signi(int(CELLS[positions[unit]].x - CELLS[origin].x)) == facing[selected]:
			return unit
		best = unit
	return best

func spray_lane(direction_cell: int, stop_at_unit: bool = true, fighter: int = -1, from_cell: int = -1) -> Array[int]:
	var lane: Array[int] = []
	var unit := selected if fighter < 0 else fighter
	var origin := positions[unit] if from_cell < 0 else from_cell
	if direction_cell not in options(origin):
		return lane
	var path: Array = UPPER if origin in UPPER and direction_cell in UPPER else LOWER
	var start: int = path.find(origin)
	var direction := signi(path.find(direction_cell) - start)
	var limit := 2 if kits[unit] == WIDE_SPRAY else 3
	var level: float = CELLS[origin].y
	for step in range(1, limit + 1):
		var index := start + step * direction
		if index < 0 or index >= path.size():
			break
		var cell: int = path[index]
		if absf(CELLS[cell].y - level) > 30.0:
			break
		lane.append(cell)
		if stop_at_unit and kits[unit] == NARROW_SPRAY and occupant(cell) not in [-1, unit]:
			break
	return lane

func spray_direction_for(cell: int) -> int:
	for neighbor in options(positions[selected]):
		if cell in spray_lane(neighbor, false):
			return neighbor
	return -1

func spray_targets(lane: Array[int], ignored_unit: int = -1) -> Array[int]:
	var targets: Array[int] = []
	for cell in lane:
		var unit := occupant(cell)
		if unit >= 0 and unit != ignored_unit:
			targets.append(unit)
	return targets

func preferred_target() -> int:
	var hovered_unit := occupant(hovered_cell)
	return hovered_unit if can_attack(hovered_unit) else attack_target()

func spray_cost(fighter: int) -> int:
	return WIDE_SPRAY_COST if kits[fighter] == WIDE_SPRAY else SPRAY_COST

func spray_damage(fighter: int, hit_index: int) -> int:
	return 1 if kits[fighter] == WIDE_SPRAY and hit_index > 0 else 2

func can_spray(fighter: int = -1) -> bool:
	var unit := selected if fighter < 0 else fighter
	return is_sprayer(unit) and positions[unit] != IMPACT_CELL and not attacked[unit] \
		and points >= spray_cost(unit) and grabbed_by(unit) < 0

func spray_has_target(direction_cell: int) -> bool:
	return not spray_targets(spray_lane(direction_cell)).is_empty()

func fire_spray(direction_cell: int) -> void:
	if not aiming or not can_spray():
		return
	var lane := spray_lane(direction_cell)
	var targets := spray_targets(lane)
	if targets.is_empty():
		return
	var origin := positions[selected]
	var last_cell: int = lane.back()
	face_toward(selected, origin, last_cell)
	spray_wide = kits[selected] == WIDE_SPRAY
	var muzzle_offset := Vector2(-facing[selected] * 44, -21)
	spray_from = CELLS[origin] + muzzle_offset
	spray_to = CELLS[last_cell] + Vector2(0, -21)
	points -= spray_cost(selected)
	attacked[selected] = true
	aiming = false
	play_strike("spray", targets, 0.60, 0.48)
	var allies := 0
	for unit in targets:
		allies += 1 if unit / 2 == active else 0
	notice = "Výstřik zasáhl %d. Vlastní v zásahu: %d." % [targets.size(), allies]
	for index in range(targets.size()):
		damage_unit(targets[index], spray_damage(selected, index))

func update_hint() -> void:
	if phase != "battle" or motion_left > 0.0 or bot_turn() or training_locked():
		return
	if lesson >= 0:
		status.text = Training.objective(self)
	if aiming:
		var lane := spray_lane(spray_direction_for(hovered_cell))
		if lane.is_empty():
			status.text = "Levý klik potvrdí výstřik. Pravý klik nebo Esc zruší míření."
			return
		var targets := spray_targets(lane)
		if targets.is_empty():
			status.text = "Tímto směrem není žádný cíl."
			return
		var friendly := 0
		for target in targets:
			friendly += 1 if target / 2 == active else 0
		var hits := "2 + 1 poškození" if targets.size() > 1 else "2 poškození"
		status.text = "Výstřik za %d AB · soupeři %d · vlastní %d · %s" % [
			spray_cost(selected), targets.size() - friendly, friendly, hits]
	elif can_aim_grip(hovered_cell):
		status.text = "Pravý klik · přetlačit drženého brouka o pole za %d AB." % SHOVE_GRIP_COST
		return
	elif hovered_cell >= 0 and occupant(hovered_cell) < 0:
		var route: Array = reachable().get(hovered_cell, [])
		if route.is_empty():
			status.text = Training.objective(self) if lesson >= 0 else notice
		elif held[selected] >= 0:
			status.text = "Pravý klik · stáhnout drženého brouka o pole za 1 AB."
		elif hovered_cell in CONTROL_CELLS:
			status.text = "Obsadit za %d AB. Bod se započítá po soupeřově tahu, pokud u něj nemá volného brouka." % route.size()
		else:
			status.text = "Pravý klik · přesun za %d AB." % route.size()
		return
	var unit := occupant(hovered_cell)
	if lesson < 0 and unit == (selected ^ 1) and can_swap(selected):
		status.text = "Kliknutím vybereš spojence. V vymění pozice za 2 AB."
		return
	if can_aim_at_enemy(unit):
		status.text = "Pravý klik otevře náhled výstřiku. Levý klik potvrdí směr."
	elif can_attack(unit):
		if kits[selected] == SCOUT:
			status.text = "Pravý klik · výpad a kousnutí za 2 AB." if scout_approach(selected, unit) >= 0 \
				else "Pravý klik · kousnutí za 2 AB."
		elif kits[selected] in [2, 3]:
			status.text = "Útok za 2 AB · 1 poškození. Oporu zruší, sevření neprojde." if braced[unit] \
				else "Pravý klik · sevření za 2 AB a 1 poškození. Pak můžeš soupeře odtáhnout."
		else:
			var result := horn_result(unit)
			var details := " bez posunu" if result.x == positions[unit] else " a vytlačení"
			if braced[unit]:
				details = " a prolomení opory"
			if result.x == IMPACT_CELL:
				details = " včetně pádu z lávky"
			status.text = "Pravý klik · útok za 2 AB, %d poškození%s." % [result.y, details]
	else:
		status.text = Training.objective(self) if lesson >= 0 else notice

func can_swap(unit: int) -> bool:
	var ally := unit ^ 1
	return points >= SWAP_COST and health[ally] > 0 and positions[ally] in options(positions[unit]) \
		and positions[unit] != IMPACT_CELL and positions[ally] != IMPACT_CELL \
		and grabbed_by(unit) < 0 and grabbed_by(ally) < 0 and held[unit] < 0 and held[ally] < 0

func swap_friendly() -> void:
	if phase != "battle" or paused or training_locked() or motion_left > 0.0 or bot_turn() or aiming or not can_swap(selected):
		return
	var ally := selected ^ 1
	var origin := positions[selected]
	var destination := positions[ally]
	positions[selected] = destination
	positions[ally] = origin
	braced[selected] = false
	braced[ally] = false
	face_toward(selected, destination, origin)
	face_toward(ally, origin, destination)
	points -= SWAP_COST
	check_control_hold()
	play_motion(0.52, selected)
	swapping_unit = selected
	swapping_partner = ally
	notice = "Brouci si vyměnili pozice za 2 AB."
	refresh()

func can_brace(unit: int) -> bool:
	return points >= BRACE_COST and not attacked[unit] and not braced[unit] and health[unit] > 0 \
		and positions[unit] in CONTROL_CELLS and grabbed_by(unit) < 0 and held[unit] < 0

func brace_selected() -> void:
	if phase != "battle" or paused or training_locked() or motion_left > 0.0 or bot_turn() or aiming:
		return
	apply_brace()
	refresh()

func apply_brace() -> void:
	if not can_brace(selected):
		return
	points -= BRACE_COST
	braced[selected] = true
	attacked[selected] = true
	notice = "Brouk se zapřel místo útoku. První zásah ho neposune ani nesevře."

func use_ability(clicked_target: int = -1) -> void:
	var captor := grabbed_by(selected)
	if captor >= 0 and points > 0:
		held[captor] = -1
		points -= 1
		notice = "Brouk se vyprostil za 1 AB."
		return
	if held[selected] >= 0:
		held[selected] = -1
		notice = "Roháč pustil soupeře."
		return
	if is_sprayer(selected):
		if can_spray():
			aiming = not aiming
		return
	var enemy := clicked_target if clicked_target >= 0 else preferred_target()
	if not can_attack(enemy):
		return
	points -= 2
	attacked[selected] = true
	var origin := positions[selected]
	var target := positions[enemy]
	face_toward(selected, target, origin)
	if kits[selected] in [2, 3]:
		if braced[enemy]:
			play_strike("grapple", [enemy], 0.55, 0.48, -1, selected)
			notice = "Roháč prolomil oporu. Soupeř zůstal na místě."
			damage_unit(enemy, 1)
			return
		held[selected] = enemy
		play_strike("grapple", [enemy], 0.55, 0.48, -1, selected)
		notice = "Roháč sevřel soupeře. Pravým klikem ho stáhni nebo přetlač na volné pole."
		damage_unit(enemy, 1)
		return
	if kits[selected] == SCOUT:
		var approach := scout_approach(selected, enemy)
		if approach >= 0:
			positions[selected] = approach
			braced[selected] = false
			check_control_hold()
			notice = "Svižník přiběhl a kousl za 1 poškození."
		else:
			notice = "Svižník kousl za 1 poškození."
		play_strike("scout", [enemy], 0.42, 0.61, selected)
		damage_unit(enemy, 1)
		return
	var result := horn_result(enemy)
	var destination := result.x
	var damage := result.y
	play_strike("horn", [enemy], 0.58 if destination == IMPACT_CELL else 0.49, 0.42)
	if destination != target:
		clear_grapple(enemy)
		positions[enemy] = destination
		check_control_hold()
		if destination == IMPACT_CELL:
			falling_unit = enemy
			fall_direction = facing[selected]
	if damage > 1:
		notice = "Pád do jámy! Soupeř ztrácí %d životy." % damage
	elif braced[enemy]:
		notice = "Opora povolila, soupeř zůstal na místě a ztratil 1 život."
	elif kits[selected] == 0 and (origin not in UPPER or target not in UPPER):
		notice = "Nízký strop brání odpáčení. Zásah za 1 život."
	elif destination == target:
		notice = "Za soupeřem není volné pole. Zásah za 1 život."
	else:
		notice = "Soupeř ztrácí 1 život a ustupuje o %d pole." % (1 if destination in options(target) else 2)
	damage_unit(enemy, damage)

func horn_result(enemy: int, fighter: int = -1) -> Vector2i:
	var attacker := selected if fighter < 0 else fighter
	var origin := positions[attacker]
	var target := positions[enemy]
	if braced[enemy]:
		return Vector2i(target, 1)
	if kits[attacker] == 0 and target == BRIDGE_POINT and occupant(IMPACT_CELL) < 0:
		return Vector2i(IMPACT_CELL, 3)
	var path: Array = UPPER if origin in UPPER and target in UPPER else LOWER
	var direction := signi(path.find(target) - path.find(origin))
	var distance := 1 if kits[attacker] == 1 else (2 if path == UPPER else 0)
	var destination := target
	for step in range(1, distance + 1):
		var next_index := path.find(target) + direction * step
		if next_index < 0 or next_index >= path.size() or occupant(path[next_index]) >= 0:
			break
		destination = path[next_index]
	return Vector2i(destination, 1)

func clear_grapple(unit: int) -> void:
	var captor := grabbed_by(unit)
	if captor >= 0:
		held[captor] = -1
	held[unit] = -1

func damage_unit(unit: int, damage: int) -> void:
	braced[unit] = false
	health[unit] = maxi(0, health[unit] - damage)
	if health[unit] == 0:
		check_control_hold()
		clear_grapple(unit)
		notice += " Brouk vyřazen."
		if team_health(unit / 2) == 0:
			finish(1 - unit / 2, "vyřazení soupeře")

func team_health(player: int) -> int:
	return health[player * 2] + health[player * 2 + 1]

func check_control_hold() -> void:
	for index in range(CONTROL_CELLS.size()):
		if defending_units[index] >= 0 and occupant(CONTROL_CELLS[index]) != defending_units[index]:
			defending_units[index] = -1

func point_contested(cell: int, owner: int) -> bool:
	for neighbor in options(cell):
		var challenger := occupant(neighbor)
		if challenger >= 0 and challenger / 2 != owner and grabbed_by(challenger) < 0:
			return true
	return false

func end_turn() -> void:
	check_control_hold()
	var defender := 1 - active
	var earned := 0
	var contested := 0
	var armed := 0
	for index in range(CONTROL_CELLS.size()):
		if defending_units[index] >= 0:
			if point_contested(CONTROL_CELLS[index], defender):
				contested += 1
			else:
				earned += 1
		var holder := occupant(CONTROL_CELLS[index])
		defending_units[index] = holder if holder >= 0 and holder / 2 == active else -1
		if defending_units[index] >= 0:
			armed += 1
	control_score[defender] = mini(SCORE_TO_WIN, control_score[defender] + earned)
	if control_score[defender] == SCORE_TO_WIN:
		finish(defender, "kontrola bojiště")
		return
	active = defender
	bot_delay = 0.35
	selected = active * 2
	if health[selected] == 0:
		selected += 1
	attacked.fill(false)
	braced[active * 2] = false
	braced[active * 2 + 1] = false
	points = MAX_AP
	aiming = false
	round_number += 1 if active == opening_player else 0
	notice = "Na tahu je počítač." if bot_turn() else "Na tahu je hráč %d." % (active + 1)
	if earned > 0:
		notice += " Zisk za obranu: +%d." % earned
	if contested > 0:
		notice += " Zablokované body: %d." % contested
	elif armed > 0:
		notice += " Soupeř brání %s." % ("jeden bod" if armed == 1 else "oba body")

func finish(winner: int, reason: String) -> void:
	phase = "finished"
	if versus_bot:
		notice = "%s · %s." % ["Vítězíš" if winner == 0 else "Vítězí počítač", reason]
	else:
		notice = "Vítězí hráč %d · %s." % [winner + 1, reason]

func toggle_pause() -> void:
	if phase not in ["workshop", "battle"]:
		return
	paused = not paused
	refresh()
	queue_redraw()

func perform(action: int) -> void:
	if paused:
		if action == 0:
			toggle_pause()
		elif action == 1:
			get_tree().reload_current_scene()
		elif action == 2:
			toggle_fullscreen()
		return
	if buttons[action].disabled or motion_left > 0.0 or bot_turn():
		return
	if lesson_result != 0:
		if action == 2 and lesson_result > 0:
			advance_lesson()
		elif action == 3:
			start_lesson(lesson)
		return
	if training_locked():
		return
	match phase:
		"mode":
			if action == 2:
				start_lesson(0)
			elif action == 3:
				toggle_fullscreen()
			else:
				choose_mode(action == 0)
		"workshop":
			if action < 2:
				switch_kit(action)
			elif action == 2:
				lock_choice()
			elif versus_bot:
				opening_player = 1 - opening_player
		"battle":
			if action < 2:
				var neighbor := options(positions[selected])[action]
				if aiming:
					fire_spray(neighbor)
				elif can_aim_grip(neighbor):
					shove_captive()
				else:
					move_unit(neighbor)
			elif action == 2:
				use_ability()
			elif lesson < 0:
				end_turn()
			elif lesson == 0:
				practice_reply = 0.65
				end_turn()
			else:
				start_lesson(lesson)
		"finished":
			get_tree().reload_current_scene()
			return
	refresh()

func configure(index: int, caption: String, enabled: bool = true) -> void:
	buttons[index].visible = not caption.is_empty()
	buttons[index].text = caption
	buttons[index].tooltip_text = "Zkratka: %s" % OS.get_keycode_string(ACTION_KEYS[index])
	buttons[index].disabled = not enabled or caption.is_empty() or motion_left > 0.0

func kit_label(kit: int) -> String:
	return "%s   %d b." % [KITS[kit], PRICES[kit]]

func refresh() -> void:
	update_cursor()
	status.text = notice
	hud.visible = phase != "mode"
	detail.visible = phase != "mode"
	hud.position = Vector2(33, 24)
	detail.position = Vector2(33, 69)
	for button in buttons:
		BoardTheme.clear_emphasis(button)
	switch_button.position = Vector2(823, 26)
	for index in range(lineup_buttons.size()):
		var slot := index / KITS.size()
		var kit := index % KITS.size()
		var unit := active * 2 + slot
		var option := lineup_buttons[index]
		option.visible = phase == "workshop" and not paused
		option.disabled = PRICES[kit] + PRICES[kits[unit ^ 1]] > BUDGET
		if kit == kits[unit]:
			BoardTheme.emphasize(option, TEAM[active])
		else:
			BoardTheme.clear_emphasis(option)
	switch_button.visible = phase == "battle" and not bot_turn() and not paused and not training_locked()
	switch_button.disabled = health[selected ^ 1] == 0 or motion_left > 0.0
	switch_button.text = "Tab  Druhý brouk"
	brace_button.visible = phase == "battle" and not bot_turn() and not paused and lesson < 0
	brace_button.disabled = motion_left > 0.0 or aiming or not can_brace(selected)
	brace_button.text = "Zapřený" if braced[selected] else "G  Zapřít se  ·  2 AB"
	swap_button.visible = brace_button.visible
	swap_button.disabled = motion_left > 0.0 or aiming or not can_swap(selected)
	swap_button.text = "V  Vyměnit pozice  ·  2 AB"
	pause_button.visible = phase in ["battle", "workshop"] and not paused
	retry_button.visible = lesson >= 0 and not paused and not training_locked()
	retry_button.disabled = motion_left > 0.0
	bot_lineup_button.visible = phase == "workshop" and versus_bot and not paused
	if paused:
		status.text = ""
		hud.visible = false
		detail.visible = false
		buttons[0].position = Vector2(326, 390)
		buttons[1].position = Vector2(551, 390)
		for index in range(2):
			buttons[index].size = Vector2(202, 44)
		configure(0, "Pokračovat")
		configure(1, "Ukončit do menu")
		buttons[2].position = Vector2(326, 350)
		buttons[2].size = Vector2(427, 34)
		configure(2, "Do okna   ·   F11" if fullscreen() else "Celá obrazovka   ·   F11")
		buttons[2].disabled = false
		configure(3, "")
		buttons[0].disabled = false
		buttons[1].disabled = false
		BoardTheme.emphasize(buttons[0], TEAM[0])
		return
	match phase:
		"mode":
			status.text = ""
			buttons[0].position = Vector2(73, 425)
			buttons[0].size = Vector2(248, 52)
			buttons[1].position = Vector2(333, 425)
			buttons[1].size = Vector2(248, 52)
			BoardTheme.emphasize(buttons[0], TEAM[0])
			configure(0, "Proti počítači")
			configure(1, "Hotseat pro dva")
			buttons[2].position = Vector2(73, 487)
			buttons[2].size = Vector2(508, 40)
			configure(2, "Výcvik · 4 krátké situace")
			buttons[3].position = Vector2(73, 535)
			buttons[3].size = Vector2(508, 35)
			configure(3, "Do okna   ·   F11" if fullscreen() else "Celá obrazovka   ·   F11")
		"workshop":
			reset_action_layout()
			BoardTheme.emphasize(buttons[2], TEAM[active])
			var spent: int = PRICES[kits[active * 2]] + PRICES[kits[active * 2 + 1]]
			hud.text = "DÍLNA   /   HRÁČ %d   /   %02d s   /   ZBÝVÁ %d Z %d B." % [
				active + 1, ceili(seconds_left), BUDGET - spent, BUDGET]
			detail.text = "Vyber dva brouky. Cena v seznamu zahrnuje brouka i jeho výbavu."
			status.text = "Vyber brouka a výbavu v obou slotech. Po vypršení času se sestava potvrdí."
			if versus_bot:
				status.text = "Počítač · %s: %s + %s" % [
					BOT_LINEUP_NAMES[bot_lineup_index], KITS[kits[2]], KITS[kits[3]]]
			configure(0, "Změnit brouka 1")
			configure(1, "Změnit brouka 2")
			configure(2, "Potvrdit sestavu")
			configure(3, ("Začíná počítač" if opening_player == 1 else "Začínáš ty") if versus_bot else "")
		"battle":
			reset_action_layout()
			var title := "POČÍTAČ" if bot_turn() else "HRÁČ %d" % (active + 1)
			hud.text = title
			detail.text = "%d   %s   ·   %d/%d HP" % [selected % 2 + 1, KITS[kits[selected]], health[selected], MAX_HP]
			if lesson >= 0:
				hud.text = "VÝCVIK %d/%d" % [lesson + 1, Training.LESSONS.size()]
				detail.text = Training.LESSONS[lesson].title + "   ·   " + detail.text
				status.text = Training.objective(self)
				if training_locked():
					configure_training_result()
					return
			if bot_turn():
				for index in range(4):
					configure(index, "")
				return
			BoardTheme.emphasize(buttons[3], TEAM[active])
			var targets := options(positions[selected])
			var is_held := grabbed_by(selected) >= 0
			for index in range(2):
				var to: int = targets[index]
				var caption := "Doleva" if CELLS[to].x < CELLS[positions[selected]].x else "Doprava"
				if positions[selected] == IMPACT_CELL:
					caption = "Vylézt vlevo" if index == 0 else "Vylézt vpravo"
				elif positions[selected] in [0, 6] and to in [7, 11]:
					caption = "Do tunelu"
				elif positions[selected] in [7, 11] and to in [0, 6]:
					caption = "Na povrch"
				if aiming:
					configure(index, "%s  ·  %d AB" % [caption, spray_cost(selected)], spray_has_target(to))
				elif held[selected] >= 0 and occupant(to) == held[selected]:
					configure(index, "Přetlačit  ·  %d AB" % SHOVE_GRIP_COST, can_aim_grip(to))
				elif held[selected] >= 0:
					configure(index, "Stáhnout  ·  1 AB", points > 0 and occupant(to) < 0)
				else:
					configure(index, "%s  ·  1 AB" % caption, points > 0 and occupant(to) < 0 and not is_held)
			if is_held:
				configure(2, "Vyprostit se  ·  1 AB", points >= 1)
			elif held[selected] >= 0:
				configure(2, "Pustit soupeře")
			elif positions[selected] == IMPACT_CELL:
				configure(2, "Nejdřív vylez z jámy", false)
			elif attacked[selected]:
				configure(2, "Útok už použit", false)
			elif is_sprayer(selected):
				configure(2, "Zrušit míření" if aiming else "Mířit výstřikem  ·  %d AB" % spray_cost(selected), can_spray())
			else:
				var ability: String = "Výpad / kousnutí" if kits[selected] == SCOUT else ["Odpáčit", "Podrazit", "Sevřít", "Sevřít"][kits[selected]]
				var target := preferred_target()
				if target >= 0:
					ability += " %d" % (target % 2 + 1)
				configure(2, "%s  ·  2 AB" % ability, points >= 2 and target >= 0)
			if lesson == 0:
				configure(3, "Předat tah   ·   Enter", occupant(TUNNEL_POINT) in [0, 1])
			elif lesson > 0:
				configure(3, "")
				if held[selected] < 0 and not buttons[2].disabled:
					BoardTheme.emphasize(buttons[2], TEAM[0])
			else:
				configure(3, "Předat tah   ·   Enter", not aiming)
		"finished":
			reset_action_layout()
			BoardTheme.emphasize(buttons[0], TEAM[0])
			hud.text = "BUG BANG   /   KONEC DUELU"
			detail.text = "Kontrolní body   ·   Žlutí %d : %d Tyrkysoví" % control_score
			configure(0, "Nový duel")
			for index in range(1, 4):
				configure(index, "")

func configure_training_result() -> void:
	for index in range(4):
		configure(index, "")
	if active == 1:
		status.text = "Tréninkový soupeř předává tah. Sleduj skóre v horní liště."
		return
	if lesson_result > 0:
		var last := lesson + 1 == Training.LESSONS.size()
		status.text = "Výcvik dokončen. V menu můžeš zkusit duel." if last else "Splněno. Pokračuj do další situace."
		configure(2, "Do hlavního menu" if last else "Další situace ↵")
		BoardTheme.emphasize(buttons[2], TEAM[0])
	else:
		status.text = "Zásah spojence. Přesuň ho mimo dosah a zkus výstřik znovu."
	configure(3, "Zopakovat situaci")

func reset_action_layout() -> void:
	for index in range(buttons.size()):
		buttons[index].position = Vector2(33 + index * 257, 638)
		buttons[index].size = Vector2(243, 44)

func text_at(at: Vector2, caption: String, size: int, color: Color = PAPER) -> void:
	draw_string(skin.default_font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1080, 700), INK)
	if phase == "mode":
		draw_mode()
		return
	if phase == "workshop":
		draw_workshop()
	else:
		draw_landscape()
		draw_battle()
		draw_board_hud()
	if paused:
		draw_rect(Rect2(0, 0, 1080, 700), Color("#10191bbd"))
		draw_style_box(BoardTheme.panel(Color("#172629"), BoardTheme.BORDER, 1, 10), Rect2(300, 228, 480, 232))
		text_at(Vector2(326, 292), "Pauza", 38)
		text_at(Vector2(326, 338), "Zápas i čas v dílně jsou pozastavené.", 16, BoardTheme.MUTED)

func draw_landscape() -> void:
	draw_rect(Rect2(0, 109, 1080, 470), Color("#9cbfc2"))
	if sky != null:
		draw_texture_rect(sky, Rect2(0, 109, 1080, 470), false)
	else:
		for x in [125, 287, 505, 750, 936]:
			draw_line(Vector2(x - 30, 365), Vector2(x, 164), Color("#84aaa7"), 4, true)
			for offset in [-21, 21]:
				draw_set_transform(Vector2(x + offset, 171), offset / 55.0, Vector2(1.0, 0.48))
				draw_circle(Vector2.ZERO, 29, Color("#84aaa7"), true, -1, true)
		draw_set_transform(Vector2.ZERO)
	var terrain := PackedVector2Array([
		Vector2(0, 325), CELLS[0], CELLS[1], CELLS[2], Vector2(462, 411), CELLS[3],
		Vector2(618, 411), CELLS[4], CELLS[5], CELLS[6], Vector2(1080, 325),
		Vector2(1080, 580), Vector2(0, 580)])
	draw_colored_polygon(terrain, Color("#8b5543"))
	var surface := terrain.slice(0, 11)
	for stratum in range(3):
		var points_on_surface := PackedVector2Array()
		for position in surface:
			points_on_surface.append(position + Vector2(0, 10 + stratum * 24))
		draw_polyline(points_on_surface, [Color("#ac7050"), Color("#9a614a"), Color("#7c493b")][stratum], 18, true)
	for mark in earth_marks:
		if mark.y < terrain_height(surface, mark.x) + 10:
			continue
		var dirt := Color("#e6bc89") if mark.z > 0.52 else Color("#452d28")
		dirt.a = lerpf(0.13, 0.33, mark.z)
		draw_line(Vector2(mark.x, mark.y), Vector2(mark.x + 2.0 + mark.z * 11.0, mark.y + 1.0), dirt, 1 + mark.z * 2, true)
	draw_polyline(surface, Color("#533d2d"), 10, true)
	draw_polyline(surface, Color("#b68e59"), 6, true)
	for root in roots:
		var y := terrain_height(surface, root.x)
		if y > 325.0:
			continue
		var tint := Color("#818350").lerp(Color("#b1a96b"), root.z)
		draw_line(Vector2(root.x, y + 1), Vector2(root.x + 3 + root.z * 5, y - root.y * 0.55), tint, 1.8, true)
	draw_line(Vector2(0, 571), Vector2(1080, 571), Color("#704738"), 3)
	var tunnel: PackedVector2Array = []
	for cell in LOWER:
		tunnel.append(CELLS[cell] - Vector2(0, 27))
	draw_polyline(tunnel, Color("#634238"), 69, true)
	draw_polyline(tunnel, Color("#b6805b"), 63, true)
	draw_polyline(tunnel, Color("#354b50"), 55, true)
	var tunnel_shadow := PackedVector2Array()
	for position in tunnel:
		tunnel_shadow.append(position - Vector2(0, 21))
	draw_polyline(tunnel_shadow, Color("#293d42"), 7, true)
	draw_string(skin.default_font, Vector2(470, 392), "PÁD  −2 HP", HORIZONTAL_ALIGNMENT_CENTER, 140, 14, INK)
	draw_rect(Rect2(381, 300, 318, 12), Color("#5d453b"))
	draw_line(Vector2(387, 301), Vector2(693, 301), Color("#c9965e"), 4)
	for x in range(393, 694, 23):
		draw_line(Vector2(x, 302), Vector2(x, 311), Color("#8c684e"), 2)
func terrain_height(surface: PackedVector2Array, x: float) -> float:
	for index in range(1, surface.size()):
		if x <= surface[index].x:
			var start := surface[index - 1]
			var end := surface[index]
			return lerpf(start.y, end.y, inverse_lerp(start.x, end.x, x))
	return surface[-1].y

func draw_mode() -> void:
	if sky != null:
		draw_texture_rect(sky, Rect2(0, 0, 1080, 700), false)
	draw_rect(Rect2(0, 0, 1080, 700), Color("#111c20a3"))
	draw_style_box(BoardTheme.panel(Color("#142226f2"), Color("#395158"), 1, 12), Rect2(45, 122, 569, 474))
	draw_rect(Rect2(74, 175, 39, 5), TEAM[0])
	text_at(Vector2(72, 254), "BUG BANG", 78)
	text_at(Vector2(75, 299), "Tahové souboje obrněných brouků", 24)
	text_at(Vector2(75, 336), "Udrž lávku nebo tunel přes tah soupeře.", 18, BoardTheme.MUTED)
	text_at(Vector2(75, 363), "Volný soupeř vedle bodu zablokuje skórování.", 18, BoardTheme.MUTED)
	text_at(Vector2(75, 390), "První tým se třemi body vyhrává.", 18, BoardTheme.MUTED)
	draw_beetle(Vector2(815, 425), 0, -1, 2.8)
	draw_beetle(Vector2(906, 570), 3, -1, 2.25)

func draw_workshop() -> void:
	draw_rect(Rect2(0, 109, 1080, 471), Color("#182b2e"))
	for x in range(0, 1080, 24):
		draw_line(Vector2(x, 109), Vector2(x, 579), Color("#244044"))
	for y in range(109, 580, 24):
		draw_line(Vector2(0, y), Vector2(1080, y), Color("#244044"))
	for slot in range(2):
		var unit := active * 2 + slot
		var x := 60 + slot * 510
		draw_style_box(BoardTheme.panel(Color("#172629"), Color("#41585b"), 1, 8), Rect2(x - 13, 128, 476, 433))
		draw_style_box(BoardTheme.panel(Color("#233b3d"), Color("#3d5a5a"), 1, 6), Rect2(x, 143, 450, 151))
		text_at(Vector2(x + 15, 168), "BROUK %02d" % (slot + 1), 13, BoardTheme.MUTED)
		draw_beetle(Vector2(x + 215, 249), unit, 1, 1.34)
		text_at(Vector2(x + 15, 271), kit_label(kits[unit]), 15)
		text_at(Vector2(x + 433 - skin.default_font.get_string_size(KIT_ROLES[kits[unit]], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, 271),
			KIT_ROLES[kits[unit]], 13, TEAM[active])
	draw_rect(Rect2(0, 108, 1080 * seconds_left / WORKSHOP_SECONDS, 3), TEAM[active])
	draw_line(Vector2(33, 625), Vector2(1047, 625), BoardTheme.BORDER)

func draw_board_hud() -> void:
	draw_line(Vector2(0, 108), Vector2(1080, 108), BoardTheme.BORDER)
	draw_line(Vector2(33, 625), Vector2(1047, 625), BoardTheme.BORDER)
	if phase != "battle":
		return
	if not bot_turn():
		text_at(Vector2(33, 623), "Levý klik vybírá · Pravý klik zadává příkaz · Tab střídá brouky", 12, BoardTheme.MUTED)
	draw_style_box(BoardTheme.panel(Color("#1e3034"), BoardTheme.BORDER), Rect2(342, 22, 380, 39))
	for player in range(2):
		var x := 362 + player * 192
		text_at(Vector2(x, 47), "ŽLUTÍ" if player == 0 else "TYRKYSOVÍ", 15, TEAM[player])
		var offset := 58 if player == 0 else 88
		for point in range(SCORE_TO_WIN):
			var at := Vector2(x + offset + point * 17, 41)
			draw_circle(at, 5.3, TEAM[player] if point < control_score[player] else Color("#506668"), true, -1, true)
	if lesson < 0:
		text_at(Vector2(159, 49), "KOLO %02d" % round_number, 14, BoardTheme.MUTED)
	text_at(Vector2(237, 49), "%d AB" % points, 18, TEAM[active])
	for point in range(MAX_AP):
		draw_rect(Rect2(238 + point * 11, 58, 8, 3), TEAM[active] if point < points else Color("#3b5155"))

func draw_battle() -> void:
	var routes := {}
	var aim_lane: Array[int] = []
	var threatened: Array[int] = []
	if phase == "battle" and motion_left == 0.0 and not bot_turn() and not training_locked():
		if aiming:
			aim_lane = spray_lane(spray_direction_for(hovered_cell))
			threatened = spray_targets(aim_lane)
			for neighbor in options(positions[selected]):
				var lane := spray_lane(neighbor)
				if not lane.is_empty():
					draw_spray_band(CELLS[positions[selected]], CELLS[lane.back()], kits[selected] == WIDE_SPRAY,
						Color(SPRAY_COLOR, 0.26 if lane == aim_lane else 0.10))
		else:
			routes = reachable()
	for cell in range(CELLS.size()):
		var available: bool = routes.has(cell)
		draw_line(CELLS[cell] - Vector2(16, 0), CELLS[cell] + Vector2(16, 0), PAPER if available else Color("#dcaa85"), 4)
		if available:
			draw_arc(CELLS[cell] - Vector2(0, 2), 12, 0, TAU, 30, TEAM[active], 2.5 if hovered_cell == cell else 1.3, true)
	if phase == "battle" and motion_left == 0.0 and held[selected] >= 0 and not bot_turn() and not training_locked():
		var grip_cell := grip_destination(selected, held[selected])
		if grip_cell >= 0 and points >= SHOVE_GRIP_COST:
			var at: Vector2 = CELLS[grip_cell] - Vector2(0, 3)
			draw_arc(at, 16, 0, TAU, 30, TEAM[active], 2.4, true)
			var captive_at: Vector2 = CELLS[positions[held[selected]]] - Vector2(0, 3)
			if can_aim_grip(hovered_cell):
				draw_dashed_line(captive_at, at, TEAM[active], 2.0, 6.0)
	var hovered_route: Array = routes.get(hovered_cell, [])
	if not hovered_route.is_empty():
		var path := PackedVector2Array([CELLS[positions[selected]] - Vector2(0, 2)])
		for cell in hovered_route:
			path.append(CELLS[cell] - Vector2(0, 2))
		draw_polyline(path, TEAM[active], 2.0, true)

	for index in range(CONTROL_CELLS.size()):
		draw_control_point(index)
	if lesson >= 0 and not training_locked() and motion_left == 0.0:
		var focus := Training.focus_cell(self)
		if focus >= 0:
			var at: Vector2 = CELLS[focus]
			var color := TEAM[0] if occupant(focus) in [-1, 0, 1] else PAPER
			draw_arc(at - Vector2(0, 2), 25, 0, TAU, 40, Color(color, 0.75), 2.0, true)
	var target := -1
	if phase == "battle" and motion_left == 0.0 and not bot_turn() and not training_locked():
		var hovered_unit := occupant(hovered_cell)
		target = preferred_target()
		if target >= 0 and target == hovered_unit and kits[selected] < 2:
			var landing := horn_result(target).x
			if landing != positions[target]:
				var at: Vector2 = CELLS[landing] - Vector2(0, 3)
				draw_dashed_line(CELLS[positions[target]] - Vector2(0, 7), at, PAPER, 1.5, 6.0)
				draw_arc(at, 17, 0, TAU, 30, ALLY_RISK, 2.5, true)
		elif target >= 0 and target == hovered_unit and kits[selected] == SCOUT:
			var approach := scout_approach(selected, target)
			if approach >= 0:
				var at: Vector2 = CELLS[approach] - Vector2(0, 3)
				draw_dashed_line(CELLS[positions[selected]] - Vector2(0, 3), at, TEAM[active], 2.0, 6.0)
				draw_arc(at, 17, 0, TAU, 30, TEAM[active], 2.5, true)

	for unit in range(4):
		var mid_strike: bool = motion_left > 0.0 and unit in strike_targets
		if health[unit] == 0 and not mid_strike:
			continue
		var hp := strike_health[unit] if mid_strike and action_progress() < strike_at else health[unit]
		var foot := movement[unit] + display_offset[unit]
		var cell := positions[unit]
		var in_tunnel: bool = cell in LOWER and cell not in [0, 6]
		var zoom := 0.72 if in_tunnel else 0.92
		var tint: Color = TEAM[unit / 2]
		draw_line(foot + Vector2(-36, 5), foot + Vector2(36, 5), tint, 5 if phase == "battle" and unit == selected else 2, true)
		draw_beetle(foot, unit, facing[unit], zoom)
		var label_x := -24.0 - facing[unit] * 16.0 if kits[unit] == 0 else -22.0
		var label_at := foot + Vector2(label_x, -56 if in_tunnel else -78)
		draw_rect(Rect2(label_at + Vector2(-5, -12), Vector2(64, 17)), INK)
		var hp_text := "%d · %d HP" % [unit % 2 + 1, hp]
		draw_string(skin.default_font, label_at, hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tint)
		if braced[unit]:
			draw_circle(label_at + Vector2(72, -4), 8, INK)
			draw_arc(label_at + Vector2(72, -4), 7, 0, TAU, 30, tint, 2, true)
			draw_line(label_at + Vector2(69, -4), label_at + Vector2(75, -4), tint, 2)
		if unit == target or unit in threatened:
			var outline := PAPER
			if unit in threatened:
				outline = ALLY_RISK if unit / 2 == active else SPRAY_COLOR
				var damage := spray_damage(selected, threatened.find(unit))
				draw_rect(Rect2(label_at + Vector2(64, -12), Vector2(27, 17)), INK)
				text_at(label_at + Vector2(68, 0), "−%d" % damage, 13, outline)
			draw_rect(Rect2(label_at + Vector2(-5, -12), Vector2(64, 17)), outline, false, 2.0)

	if strike_actor >= 0 and motion_left > 0.0:
		draw_attack_effects()

func draw_attack_effects() -> void:
	var progress := action_progress()
	if strike_kind == "spray":
		var direction := (spray_to - spray_from).normalized()
		var normal := direction.orthogonal()
		for pulse in range(3):
			var age := (progress - 0.14 - pulse * 0.095) / 0.54
			if age <= 0.0 or age >= 1.0:
				continue
			var tip := spray_from.lerp(spray_to, smoothstep(0.0, 0.70, age))
			var span := 24.0 if spray_wide else 8.0
			for drop in range(11):
				var t := float(drop + 1) / 12.0
				var center := spray_from.lerp(tip, t)
				center += normal * sin(drop * 4.0 + pulse) * span * t
				draw_circle(center, (2.5 + t * 1.6) * (1.0 - age) + 1.0, Color(SPRAY_COLOR, 0.72 * (1.0 - age)), true, -1, true)
	if progress < strike_at:
		return
	var time := (progress - strike_at) / (1.0 - strike_at)
	for index in range(strike_targets.size()):
		var point := strike_contact[index]
		if strike_kind == "grapple" or strike_kind == "scout":
			var actor_at := movement[strike_actor] + display_offset[strike_actor] - Vector2(0, 25)
			point = point.lerp(actor_at, 0.25)
		var color := SPRAY_COLOR if strike_kind == "spray" else Color("#ffcf83")
		var alpha := (1.0 - time) * 0.88
		for ray in range(7):
			var axis := Vector2.from_angle(0.45 + ray * TAU / 7.0)
			var start := point + axis * (5.0 + time * 18.0)
			draw_line(start, start + axis * (1.0 - time) * 13.0, Color(color, alpha), 2.3, true)
		if strike_kind != "spray" and time < 0.7:
			draw_arc(point, 11.0 + time * 24.0, 0, TAU, 22, Color(color, alpha * 0.45), 1.1, true)
	if falling_unit >= 0 and progress > 0.85:
		var age := (progress - 0.85) / 0.15
		var ground: Vector2 = CELLS[IMPACT_CELL]
		for grain in range(7):
			var x := (grain - 3) * age * 12.0
			var y := (7.0 + float(grain % 3) * 6.0) * sin(age * PI)
			draw_circle(ground + Vector2(x, -y), 2.8 - age, Color("#cfa478", (1.0 - age) * 0.8), true, -1, true)

func draw_control_point(index: int) -> void:
	var cell: int = CONTROL_CELLS[index]
	var at: Vector2 = CELLS[cell]
	var holder := occupant(cell)
	var color: Color = PAPER if holder < 0 else TEAM[holder / 2]
	var caption := "LÁVKA" if cell == BRIDGE_POINT else "TUNEL"
	if defending_units[index] >= 0:
		var defender := defending_units[index] / 2
		if point_contested(cell, defender):
			caption += " · SPORNÝ BOD"
			color = ALLY_RISK
		else:
			caption += " · HRÁČ %d BRÁNÍ" % (defender + 1)
	elif holder >= 0:
		caption += " · HRÁČ %d OBSAZUJE" % (holder / 2 + 1)
	var label_height := -124 if cell == BRIDGE_POINT else -113
	draw_rect(Rect2(at.x - 117, at.y + label_height, 234, 27), INK)
	draw_string(skin.default_font, at + Vector2(-115, label_height + 19), caption,
		HORIZONTAL_ALIGNMENT_CENTER, 230, 15, color)
	draw_line(at + Vector2(0, label_height + 27), at + Vector2(0, -66), Color(color, 0.65), 2.0)
	draw_rect(Rect2(at.x - 40, at.y - 8, 80, 14), Color(color, 0.27))
	draw_rect(Rect2(at.x - 40, at.y - 8, 80, 14), color, false, 2.0)
	for side in [-1, 1]:
		var edge := at + Vector2(side * 40, -8)
		draw_line(edge, edge + Vector2(0, -17), color, 3.0)

func draw_spray_band(from: Vector2, to: Vector2, wide: bool, color: Color) -> void:
	var start := from - Vector2(0, 21)
	var end := to - Vector2(0, 21)
	var half_width := Vector2(0, 18 if wide else 6)
	draw_colored_polygon(PackedVector2Array([start, end - half_width, end + half_width]), color)

func draw_beetle(at: Vector2, unit: int, direction: int, zoom: float) -> void:
	draw_set_transform(at, 0.0, Vector2(direction * zoom, zoom))
	draw_texture_rect(renderer.sprite(unit), Rect2(-72, -92, 152, 95), false)
	draw_set_transform(Vector2.ZERO)
