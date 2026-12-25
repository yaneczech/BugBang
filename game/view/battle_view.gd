class_name BattleView
extends Node3D
## Connects the rules to the scene: input, previews and event playback.

signal finished(battle: Battle)
signal changed            # an action has been played out
signal retry              # puzzle: from the start, please

var battle: Battle
var stage: Stage
var terrain := BoardTerrain.new()
var fx := Fx.new()
var views := {}
var shown_hp := {}
var fires := {}
var hud: BattleHud
var selected: BugUnit
var skill := ""
var victim := Vector2i(99, 99)
var hover := Vector2i(99, 99)
var preview: Battle
var preview_log: Array[Dictionary] = []
var incoming := {}
var history: Array[Battle] = []
var busy := false
var over := false
var paused := false
var routes := {}
var drag_orbit := false
var biome := "yard"
var pace := 1.0
var tempo := 0.75          # speed of everything that moves during playback
var actor_id := -1         # who acts right now, so that the light can follow
var rings := {}
var bases := []           # [ring, whose it is]
var halo: MeshInstance3D      # bright rim under whoever acts
var echo: MeshInstance3D      # and the wave running out of it
var auto := false
var link: Link            # online opponent; null on one computer
var my_side := BugUnit.PLAYER
var cpu := -1             # level of the computer that plays the other side, -1 for a person
var ponder := -1          # its running task
var idea := []            # and what came out of it
var pause_until := 0.0
var dice := RandomNumberGenerator.new()
var remote: Array[Dictionary] = []
var riddle := {}          # puzzle: its entry in PuzzleBook
var blows: Array = []     # puzzle: skills used so far, written like its solution
var clue := 0             # puzzle: how much of the hint is shown

func setup(state: Battle, new_biome: String, scenery_seed: int) -> void:
	battle = state
	biome = new_biome
	stage = Stage.new()
	add_child(stage)
	stage.mood(biome)
	add_child(terrain)
	terrain.build(battle, biome, scenery_seed)
	add_child(fx)
	halo = ring(Color.WHITE)
	halo.mesh = BoardLines.hoop(0.75, 0.085)
	echo = ring(Color.WHITE)
	for one in [halo, echo]: add_child(one)
	for cell in battle.cells:
		if battle.cells[cell].fire > 0: fires[cell] = fx.fire(ground(cell), battle.cells[cell].fire > 50)
	for unit in battle.units:
		# A resumed match: the fallen are gone, only bridges stay where they sank.
		if unit.alive: add_view(unit)
		elif unit.kind in ["cap", "ball"] and battle.cells[unit.pos].bridge: add_view(unit).position.y = -0.16
	hud = BattleHud.new()
	hud.view = self
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	stage.look_from(stage.home_focus + Vector3(0, 0.6, 0), 10.0, 22.0, -38.0, true)
	go_home()
	tint_side()
	refresh()
	if battle.versus: hud.banner(turn_line(), Ui.SIDES[battle.side], 1.6)
	elif battle.puzzle: hud.banner(riddle.title, Ui.GOLD, 1.5)

## The whole board; while the lessons are open it makes room for them.
func go_home() -> void:
	var taught := hud != null and hud.coach >= 0
	var window := get_viewport().get_visible_rect().size
	var narrow := clampf((2.1 - window.x / window.y) / 0.5, 0.0, 1.0)
	stage.look_from(stage.home_focus + (Vector3(1.0 + narrow * 1.3, 0, 0.1) if taught else Vector3.ZERO) + (Vector3(0, 0, 0.35) if battle.puzzle else Vector3.ZERO), 24.0 + narrow * 3.6 if taught else 22.5, 49.0, 0.0)

## May the person at this computer act right now?
func my_turn() -> bool:
	return (link == null and cpu < 0) or battle.side == my_side

func turn_line() -> String:
	if link != null or cpu >= 0: return "Tvůj tah" if my_turn() else ("Hraje počítač" if cpu >= 0 else "Hraje soupeř")
	return "Hrají %s" % Ui.SIDE_NAMES[battle.side]

func tint_side() -> void:
	var tone := Vector3(1.0, 0.55, 0.03) if battle.side == BugUnit.PLAYER else Vector3(0.07, 0.42, 1.0)
	for one in [terrain.material, terrain.water]: one.set_shader_parameter("side_light", tone)

func ground(cell: Vector2i) -> Vector3:
	var at := Hex.to_world(cell)
	return Vector3(at.x, terrain.stand_height(at.x, at.y), at.y)

func add_view(unit: BugUnit) -> Node3D:
	var node: Node3D
	if unit.team == BugUnit.PROP:
		node = Props.new()
	else:
		node = BugActor.new()
		node.ground = terrain.stand_height
		node.water = func(x, z): var c := Hex.from_world(Vector2(x, z)); return battle.cells.has(c) and battle.is_water(c)
	add_child(node)
	if node is BugActor: node.setup(unit.kind, 1 if battle.versus and unit.team == BugUnit.ENEMY else 0)
	else: node.setup(unit.kind)
	if battle.versus:
		var flag := unit.owner if unit.owner >= 0 else unit.team
		if flag < 2:
			var base := ring(Ui.SIDES[flag])
			node.add_child(base)
			base.top_level = true      # the base stays on the ground while its owner flies
			bases.append([base, node])
			if unit.team != BugUnit.PROP: rings[unit.id] = base
	node.position = ground(unit.pos)
	if node is BugActor:
		node.face(unit.dir, true)
		node.plant_all()
	node.unit_id = unit.id
	views[unit.id] = node
	shown_hp[unit.id] = unit.hp
	return node

## Coloured base under everything that belongs to a player.
func ring(color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = BoardLines.hoop(0.66, 0.075)
	node.position.y = 0.05
	node.material_override = BoardLines.paint(color, 0.95)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

# --- selection and previews --------------------------------------------------

func select(unit: BugUnit) -> void:
	if unit == null or not unit.alive or unit.team != battle.side or not my_turn():
		return
	if selected != unit and selected != null:
		Sfx.play("select", 0.04, -6.0)
		greet(unit)
	selected = unit
	skill = ""
	victim = Vector2i(99, 99)
	refresh()

## A little hop: "it is my turn".
func greet(unit: BugUnit) -> void:
	var node := node_of(unit.id)
	if node is BugActor and not busy: node.toss(node.position, 0.28, 0.22, 0.0)

## Keeps the light under whoever is acting, also while they move.
func light_active() -> void:
	var id := actor_id if busy else (selected.id if selected != null else -1)
	var node := node_of(id)
	var unit := battle.unit_by_id(id) if id >= 0 else null
	var on := node != null and unit != null and not over
	var tone := Vector3(1.0, 0.55, 0.03)
	if on and unit.team == BugUnit.ENEMY: tone = Vector3(0.07, 0.42, 1.0) if battle.versus else Vector3(1.0, 0.10, 0.03)
	var spot := Vector4(node.position.x, node.position.z, 1.0, 0) if on else Vector4.ZERO
	for one in [terrain.material, terrain.water]:
		one.set_shader_parameter("active_spot", spot)
		one.set_shader_parameter("active_light", tone)
	halo.visible = on
	echo.visible = on
	if on:
		var bright := Color(tone.x, tone.y, tone.z).lerp(Color(1.0, 0.95, 0.85), 0.75)
		var beat := fmod(Time.get_ticks_msec() * 0.0008, 1.0)
		for one in [halo, echo]:
			one.position = Vector3(node.position.x, maxf(terrain.stand_height(node.position.x, node.position.z), -0.12) + 0.055, node.position.z)
		halo.material_override.set_shader_parameter("tint", Vector3(bright.r, bright.g, bright.b))
		echo.material_override.set_shader_parameter("tint", tone)
		echo.material_override.set_shader_parameter("strength", (1.0 - beat) * 0.8)
		echo.scale = Vector3.ONE * (1.14 + beat * 0.45)
	bases = bases.filter(func(pair): return is_instance_valid(pair[0]) and is_instance_valid(pair[1]))
	for pair in bases:
		var at: Vector3 = pair[1].position
		pair[0].position = Vector3(at.x, maxf(terrain.stand_height(at.x, at.z), -0.12) + 0.05, at.z)
	for key in rings:
		if is_instance_valid(rings[key]): rings[key].visible = key != id

func choose_skill(id: String) -> void:
	if busy or selected == null:
		return
	if skill == id or id == "":
		cancel()
		return
	if not battle.can_use(selected, id):
		Sfx.play("deny", 0.0, -6.0)
		return
	skill = id
	victim = Vector2i(99, 99)
	refresh()
	if Defs.SKILLS[id].target == "self":
		show_preview(selected.pos)

func cancel() -> void:
	if victim != Vector2i(99, 99):
		victim = Vector2i(99, 99)
	else:
		skill = ""
	refresh()

func valid_cells() -> Array:
	if skill == "" or selected == null:
		return routes.keys()
	if skill == "grab" and victim != Vector2i(99, 99):
		return battle.grab_drops(selected, victim)
	if Defs.SKILLS[skill].target == "self":
		return [selected.pos]
	return battle.targets(selected, skill)

func refresh() -> void:
	preview = null
	preview_log = []
	routes = {}
	if not my_turn():
		selected = null
		skill = ""
	elif selected == null or not selected.alive or selected.team != battle.side:
		var team := battle.team(battle.side)
		selected = team[0] if not team.is_empty() else null
	if selected != null and not busy:
		routes = battle.reachable(selected, battle.move_budget(selected))
	measure_danger(battle)
	paint()
	if hover != Vector2i(99, 99) and not busy:
		show_preview(hover)

func measure_danger(state: Battle) -> void:
	incoming = {}
	var trial := state.clone()
	for unit in trial.units.duplicate():
		if unit.alive and unit.team == BugUnit.ENEMY and not unit.intent.is_empty():
			trial.strike(unit)
	for unit in trial.units:
		var now := state.unit_by_id(unit.id)
		if now != null and now.alive and now.hp > unit.hp:
			incoming[unit.id] = now.hp - unit.hp

func paint() -> void:
	terrain.clear_overlay()
	if not busy:
		var state := preview if preview != null else battle
		for foe in state.team(BugUnit.ENEMY):
			terrain.mark(state.intent_cells(foe), 2)
		if skill == "":
			terrain.mark(routes.keys(), 0)
			if routes.has(hover):
				terrain.mark(routes[hover].path, 3, true)
		else:
			terrain.mark(valid_cells(), 1)
		if preview != null and skill != "":
			terrain.mark(area_cells(), 3)
		terrain.mark([hover], 1, true)
	for spawn in battle.spawns:
		terrain.mark([spawn.at], 2, true)
	terrain.push_overlay()
	if busy: return
	var lines := terrain.lines
	var danger := []
	for foe in (preview if preview != null else battle).team(BugUnit.ENEMY): danger.append_array((preview if preview != null else battle).intent_cells(foe))
	lines.outline("danger", danger, 0.18, 0.06, Ui.RED)
	if skill == "": lines.outline("move", routes.keys(), 0.10, 0.07, Ui.SIDES[battle.side])
	else: lines.outline("aim", valid_cells(), 0.10, 0.07, Color(1.0, 0.95, 0.84))
	lines.outline("hover", [hover], 0.20, 0.085, Color(1.0, 0.98, 0.92))
	var blow := next_blow() if battle.puzzle and clue > 1 else []
	lines.outline("clue", [blow[1]] if not blow.is_empty() and selected != null and (selected.id != blow[0] or selected.pos != blow[1]) else [], 0.28, 0.10, Ui.SKY)

func area_cells() -> Array:
	var result := []
	for event in preview_log:
		match event.type:
			"spray": result.append_array(event.cells)
			"surge":
				for turn_by in [-1, 0, 1]: result.append(Hex.neighbor(preview.unit_by_id(event.id).pos, event.dir + turn_by))
			"leap":
				for dir in 6: result.append(Hex.neighbor(event.to, dir))
			"lob", "explode":
				result.append(event.at)
				for dir in 6: result.append(Hex.neighbor(event.at, dir))
	return result

func show_preview(cell: Vector2i) -> void:
	hover = cell
	preview = null
	preview_log = []
	if busy or selected == null:
		return
	var trial := battle.clone()
	var actor := trial.unit_by_id(selected.id)
	var ok := false
	if skill == "":
		if routes.has(cell):
			ok = trial.do_move(actor, cell)
	elif Defs.SKILLS[skill].target == "self":
		ok = trial.use_skill(actor, skill, selected.pos)
	elif skill == "grab":
		if victim != Vector2i(99, 99) and cell in valid_cells():
			ok = trial.use_skill(actor, skill, victim, cell)
	elif cell in valid_cells():
		ok = trial.use_skill(actor, skill, cell)
	if ok:
		preview = trial
		preview_log = trial.take_log()
		measure_danger(trial)
	else:
		measure_danger(battle)
	paint()

func click(cell: Vector2i) -> void:
	if busy or over or selected == null:
		return
	var unit := battle.at(cell) if battle.cells.has(cell) else null
	if skill == "":
		if unit != null and unit.team == battle.side:
			select(unit)
		elif routes.has(cell):
			issue({"t": "move", "id": selected.id, "to": cell})
		return
	var valid := valid_cells()
	if Defs.SKILLS[skill].target == "self":
		commit(selected.pos)
	elif cell not in valid:
		if unit != null and unit.team == battle.side and skill != "swap":
			select(unit)
		elif unit != null and battle.refusal(selected, skill, unit) != "":
			Sfx.play("deny", 0.0, -6.0)
			hud.popup(ground(cell) + Vector3(0, 1.2, 0), battle.refusal(selected, skill, unit), Ui.PAPER, 30)
		else:
			cancel()
	elif skill == "grab" and victim == Vector2i(99, 99):
		victim = cell
		Sfx.play("select", 0.0, -5.0, 1.2)
		refresh()
	elif skill == "grab":
		commit(victim, cell)
	else:
		commit(cell)

func commit(target: Vector2i, drop := Vector2i(99, 99)) -> void:
	issue({"t": "skill", "id": selected.id, "skill": skill, "at": target, "drop": drop})

## Every action, local or remote, goes through here as plain data.
func issue(command: Dictionary) -> void:
	if busy or over or not my_turn(): return
	if not obey(command): return
	if link != null:
		command.sum = battle.checksum()
		link.send(command)

func obey(command: Dictionary) -> bool:
	match command.get("t"):
		"move", "skill":
			if not command.get("id") is int: return false
			var unit := battle.unit_by_id(command.id)
			if unit == null or not unit.alive: return false
			if command.t == "move":
				if not command.get("to") is Vector2i: return false
				var before := battle.clone()
				if not battle.do_move(unit, command.to): return false
				history.append(before)
			else:
				if not (command.get("skill") is String and command.get("at") is Vector2i and command.get("drop") is Vector2i): return false
				var hero: Dictionary = Defs.HEROES[unit.kind]
				if command.skill not in hero.skills + ["brace", hero.ult]: return false
				var blow := [unit.id, unit.pos, command.skill, command.at, command.drop]
				if not battle.use_skill(unit, command.skill, command.at, command.drop): return false
				blows.append(blow)
				clue = 0
				history.clear()
			skill = ""
			victim = Vector2i(99, 99)
			run_log()
		"undo":
			if history.is_empty(): return false
			step_back()
		"end":
			skill = ""
			history.clear()
			Sfx.play("turn", 0.0, -3.0)
			battle.end_turn()
			run_log()
		_: return false
	return true

func _process(_delta: float) -> void:
	light_active()
	if cpu >= 0: play_rival()
	if remote.is_empty() or busy or over or link == null: return
	var command: Dictionary = remote.pop_front()
	if my_turn() or not obey(command) or command.get("sum") != battle.checksum():
		link.fail("Hry se rozešly, zápas nejde dohrát.")

## The computer thinks on another core, over a copy; the picture never waits for it.
func play_rival() -> void:
	if ponder >= 0:
		if not WorkerThreadPool.is_task_completed(ponder): return
		WorkerThreadPool.wait_for_task_completion(ponder)
		ponder = -1
		remote.append_array(idea if not idea.is_empty() else [{"t": "end"}])
	if my_turn() or busy or over or paused: return
	var now := Time.get_ticks_msec() * 0.001
	if remote.is_empty():
		var copy := battle.clone()
		ponder = WorkerThreadPool.add_task(func(): idea = Rival.think(copy, cpu, dice))
		pause_until = now + 0.45      # so that the eye can follow
	elif now >= pause_until:
		var command: Dictionary = remote.pop_front()
		if not obey(command):
			remote.clear()
			obey({"t": "end"})

func _exit_tree() -> void:
	if ponder >= 0: WorkerThreadPool.wait_for_task_completion(ponder)
	ponder = -1

func undo() -> void:
	if not history.is_empty(): issue({"t": "undo"})

func step_back() -> void:
	var keep := selected.id if selected != null else -1
	battle = history.pop_back()
	terrain.battle = battle
	selected = battle.unit_by_id(keep)
	skill = ""
	Sfx.play("undo", 0.0, -4.0)
	for unit in battle.units:
		if not unit.alive or not views.has(unit.id) or not is_instance_valid(views[unit.id]):
			continue
		var node: Node3D = views[unit.id]
		var at := ground(unit.pos)
		if node.position.distance_to(at) > 0.05:
			node.position = at
			if node is BugActor: node.plant_all()
		shown_hp[unit.id] = unit.hp
	refresh()
	changed.emit()

func end_turn() -> void:
	if battle.puzzle:
		if not busy and not over: retry.emit()
	else: issue({"t": "end"})

## Puzzle: the step of the solution that comes now; empty once the player took another way.
func next_blow() -> Array:
	if not battle.puzzle: return []
	var at := blows.size()
	return riddle.plan[at] if at < riddle.plan.size() and riddle.plan.slice(0, at) == blows else []

## Puzzle: can anybody still do something that hits?
func spent() -> bool:
	return not battle.team(BugUnit.PLAYER).any(func(u): return (Defs.HEROES[u.kind].skills + [Defs.HEROES[u.kind].ult]).any(func(id): return battle.can_use(u, id)))

# --- input -------------------------------------------------------------------

func cell_under(mouse: Vector2) -> Vector2i:
	var origin := stage.camera.project_ray_origin(mouse)
	var ray := stage.camera.project_ray_normal(mouse)
	var t := (origin.y - 2.2) / -ray.y
	while t < 60.0:
		var p := origin + ray * t
		if p.y <= terrain.height_at(p.x, p.z) or p.y < -0.13:
			var cell := Hex.from_world(Vector2(p.x, p.z))
			return cell if battle.cells.has(cell) else Vector2i(99, 99)
		t += 0.05
	return Vector2i(99, 99)

func _unhandled_input(event: InputEvent) -> void:
	if paused or over:
		return
	if event is InputEventMouseMotion:
		if drag_orbit:
			stage.orbit_target = clampf(stage.orbit_target - event.relative.x * 0.25, -70, 70)
			stage.pitch_target = clampf(stage.pitch_target + event.relative.y * 0.15, 28, 72)
			return
		var cell := cell_under(event.position)
		if cell != hover:
			show_preview(cell)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			drag_orbit = event.pressed
		elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			hover = cell_under(event.position)
			click(hover)
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and not busy:
			if skill != "": cancel()
			else: undo()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			stage.distance_target = maxf(9.0, stage.distance_target - 1.3)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			stage.distance_target = minf(25.0, stage.distance_target + 1.3)
	elif event is InputEventPanGesture:
		stage.distance_target = clampf(stage.distance_target + event.delta.y * 0.35, 9.0, 25.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		key(event)

func key(event: InputEventKey) -> void:
	match event.physical_keycode:
		KEY_Q: stage.orbit_target = clampf(stage.orbit_target - 30, -60, 60)
		KEY_E: stage.orbit_target = clampf(stage.orbit_target + 30, -60, 60)
		KEY_HOME, KEY_C: go_home()
		KEY_TAB: cycle()
		KEY_Z, KEY_BACKSPACE: undo()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if skill != "" and Defs.SKILLS[skill].target == "self": commit(selected.pos)
			elif not battle.puzzle or spent(): end_turn()
		KEY_R: if battle.puzzle: end_turn()
		KEY_1, KEY_2, KEY_3, KEY_4:
			var list := hud.skill_list()
			var index: int = event.physical_keycode - KEY_1
			if index < list.size(): choose_skill(list[index])

func cycle() -> void:
	var team := battle.team(battle.side)
	if not busy and selected != null and not team.is_empty():
		select(team[(team.find(selected) + 1) % team.size()])

# --- playback ----------------------------------------------------------------

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds * pace).timeout

func node_of(id: int) -> Node3D:
	var node = views.get(id)
	return node if node != null and is_instance_valid(node) else null

func run_log() -> void:
	busy = true
	actor_id = selected.id if selected != null else -1
	Engine.time_scale = tempo
	preview = null
	terrain.fade_overlay(0.35)
	paint()
	var events := battle.take_log()
	for index in events.size():
		await play(events[index], events[index + 1] if index + 1 < events.size() else {})
	await wait(0.08)
	Engine.time_scale = 1.0
	busy = false
	terrain.fade_overlay(1.0)
	for unit in battle.units:
		shown_hp[unit.id] = unit.hp
	if battle.outcome != "":
		await conclude()
		return
	if selected != null and selected.alive and selected.acted and battle.reachable(selected, battle.move_budget(selected)).is_empty():
		for unit in battle.team(battle.side):
			if not unit.acted:
				selected = unit
				greet(unit)
				break
	hover = cell_under(get_viewport().get_mouse_position()) if not auto else Vector2i(99, 99)
	refresh()
	changed.emit()

func conclude() -> void:
	over = true
	terrain.fade_overlay(0.0)
	var champions := battle.team(battle.winner if battle.versus else BugUnit.PLAYER)
	var won := battle.outcome == "win" or (battle.versus and battle.winner < 2 and not champions.is_empty())
	if (link != null or cpu >= 0) and battle.winner != my_side: won = false
	Sfx.play("win" if won else "lose", 0.0, -2.0)
	if won:
		for unit in champions:
			node_of(unit.id).cheer()
		stage.look_from(node_of(champions[0].id).position + Vector3(0, 0.4, 0), 9.0, 26.0, -24.0)
	else:
		stage.look_from(stage.home_focus, 15.0, 60.0, 14.0)
	await wait(2.1)
	finished.emit(battle)

func points_of(cells: Array) -> Array:
	return cells.map(func(c): return ground(c))

## Walks along a path. Two cells that do not touch are the mouths of a burrow: there
## the beetle goes underground instead of crossing the board.
func stroll(node: Node3D, path: Array) -> void:
	var stretch: Array = [path[0]]
	for i in range(1, path.size()):
		if Hex.distance(path[i - 1], path[i]) > 1:
			if stretch.size() > 1: await node.walk(points_of(stretch), 0.23 * pace).finished
			await dive(node, path[i - 1], path[i])
			await burrow(node, ground(path[i]), false).finished
			stretch = []
		stretch.append(path[i])
	if stretch.size() > 1: await node.walk(points_of(stretch), 0.23 * pace).finished

## Down one mouth of a burrow; ends hidden under the other one.
func dive(node: Node3D, from: Vector2i, to: Vector2i) -> void:
	Sfx.play("tunnel")
	fx.dust(ground(from), 12)
	await burrow(node, ground(from), true).finished
	node.visible = false
	await wait(0.16)
	node.position = ground(to) + Vector3(0, -DEEP, 0)
	node.visible = true
	fx.dust(ground(to), 16, 1.4)

const DEEP := 0.9

## Sinks into a mouth, or climbs out of it. Narrower on the way, so that it fits.
func burrow(node: Node3D, mouth: Vector3, down: bool) -> Tween:
	if node is BugActor:
		node.airborne = true
		node.lean_target = Vector3(0, 0, -0.8 if down else 0.6)
	var tween := create_tween()
	tween.tween_method(func(t: float):
		var k := t if down else 1.0 - t
		node.position = mouth + Vector3(0, -DEEP * k, 0)
		node.scale = Vector3.ONE * lerpf(1.0, 0.45, k), 0.0, 1.0, 0.24 * pace)
	if not down and node is BugActor:
		tween.tween_callback(func(): node.plant_all(); node.land())
	return tween

func play(event: Dictionary, following: Dictionary) -> void:
	var node := node_of(event.get("id", -1))
	if event.type in ["walk", "skill", "strike", "emerge"]: actor_id = event.id
	match event.type:
		"walk":
			if node != null and event.path.size() > 1:
				Sfx.play("step", 0.1, -8.0)
				await stroll(node, event.path)
				Sfx.play("step", 0.1, -10.0)
				await wait(0.08)
		"skill": await play_skill(event, node)
		"spray":
			var from := node.position + Vector3(0, 0.38, 0)
			var way := ground(event.cells[-1]) - node.position if not event.cells.is_empty() else Vector3.RIGHT
			fx.steam(from + way.normalized() * 0.7, node.position + way + Vector3(0, 0.3, 0))
			Sfx.play("steam")
			stage.shake(0.35, -way.normalized())
			await wait(0.16)
		"lob":
			var to := ground(event.at)
			fx.drop(node.position + Vector3(0, 0.6, 0), to + Vector3(0, 0.2, 0), event.big, 0.45 * pace)
			Sfx.play("lob")
			await wait(0.45)
			fx.explosion(to, "fire")
			Sfx.play("boom", 0.06, 0.0 if event.big else -5.0, 0.8 if event.big else 1.15)
			stage.shake(0.8 if event.big else 0.4)
			await wait(0.08)
		"dash":
			if node == null: return
			var points: Array = [node.position] + points_of(event.path)
			Sfx.play("whoosh", 0.1, -3.0)
			fx.dust(node.position, 8)
			if event.get("roll", false):
				await node.roll(points).finished
			else:
				await node.walk(points, 0.075 * pace).finished
			fx.dust(node.position, 6)
		"slide":
			if node == null: return
			var points := points_of(event.path)
			fx.dust(node.position, 6)
			if node is Props: Sfx.play("scrape", 0.08, -4.0)
			if node is Props and node.kind == "ball": fx.trail(node, Color(0.62, 0.47, 0.32, 0.5), points.size() * 0.1, 0.55)
			await node.slide(points).finished
			fx.dust(node.position, 5, 0.6)
		"toss":
			if node == null: return
			Sfx.play("whoosh", 0.05, -2.0, 0.85)
			var to := ground(event.to)
			await node.toss(to, 2.1 if event.style == "flip" else 1.0, (0.55 if event.style == "flip" else 0.38) * pace, 1.0 if event.style == "flip" else 0.0).finished
			fx.dust(to, 14, 1.2)
			Sfx.play("thud")
			stage.shake(0.25)
			if event.back:
				node.toss(ground(battle_position(event.id, node)), 0.6, 0.22, 0.0)
		"tunnel":
			if node == null: return
			await dive(node, event.from, event.to)
			node.scale = Vector3.ONE
			node.position = ground(event.to)
			if node is BugActor: node.plant_all()
			await node.toss(ground(event.to), 1.1, 0.3 * pace, 1.0).finished
		"swap":
			var other := node_of(event.other)
			Sfx.play("whoosh", 0.05, -2.0, 1.2)
			fx.wave(node.position, Color(0.4, 1.0, 0.7, 0.6), 1.0)
			fx.wave(other.position, Color(0.4, 1.0, 0.7, 0.6), 1.0)
			other.toss(ground(event.b), 1.2, 0.34 * pace, 1.0)
			await node.toss(ground(event.a), 0.5, 0.34 * pace, 0.0).finished
		"ball":
			var ball := add_view(battle.unit_by_id(event.id))
			ball.position = ground(event.at)
			ball.scale = Vector3.ONE * 0.3
			var maker := node_of(actor_id)
			if maker is BugActor and maker.kind == "dung":
				# The avalanche goes three ways: turn and shove each time.
				maker.face_point(ball.position)
				maker.strike("ram")
			fx.clods(ball.position, 7, 4.0)
			create_tween().tween_property(ball, "scale", Vector3.ONE, 0.18)
			fx.dust(ball.position, 10)
			Sfx.play("thud", 0.05, -5.0, 1.2)
			await wait(0.2)
		"hook":
			var prey := battle_node_at(event.at)
			Sfx.play("whoosh", 0.05, -2.0, 1.3)
			if prey == null: return
			fx.tether(node, prey, 0.17 * pace, 0.62 * pace)
			await wait(0.17)
			Sfx.play("slash", 0.05, -6.0, 1.3)
			stage.shake(0.25, (node.position - prey.position).normalized())
			node.strike("yank")
			await wait(0.10)
		"surge":
			var front := direction(event.dir)
			fx.surge(node.position + Vector3(0, maxf(0.0, -node.position.y) - 0.05, 0), front, 2.9, 0.75 * pace)
			Sfx.play("splash", 0.05, 1.0, 0.8)
			Sfx.play("whoosh", 0.05, -4.0, 0.6)
			stage.shake(0.5, front)
			await wait(0.16)
		"spit":
			var to := ground(event.at) + Vector3(0, 0.35, 0)
			var from := node.position + direction(event.dir) * 0.75 + Vector3(0, 0.45, 0)
			Sfx.play("spit")
			var time := clampf(from.distance_to(to) * 0.08, 0.2, 0.42)
			fx.blob(from, to, time * pace)
			await wait(time)
			fx.splat(ground(event.at))
			Sfx.play("spit", 0.05, -4.0, 0.6)
		"heal":
			shown_hp[event.id] = event.hp
			if node != null:
				hud.popup(node.position + Vector3(0, 1.0, 0), "+%d" % event.amount, Color("9be06a"), 46)
				fx.cure(node.position)
				node.flash(Color(0.45, 0.9, 0.3), 0.6)
				if node is BugActor: node.cheer()
			Sfx.play("reward", 0.0, -8.0, 1.3)
			await wait(0.22)
		"guard":
			if node != null:
				hud.popup(node.position + Vector3(0, 1.35, 0), "Štít", Ui.PAPER, 30)
				fx.bubble(node.position, Color(1.0, 0.86, 0.5))
			await wait(0.08)
		"leap":
			node.strike("coil")
			await wait(0.2)
			fx.click(node.position + Vector3(0, 0.25, 0))
			fx.dust(node.position, 14, 1.2)
			fx.trail(node, Color(1.0, 0.66, 0.3, 0.55), 0.5 * pace, 0.3, true)
			Sfx.play("block", 0.0, 1.0, 1.7)
			var to := ground(event.to)
			await node.toss(to, 3.0 if event.big else 2.0, (0.62 if event.big else 0.5) * pace, 2.0 if event.big else 1.0).finished
			fx.quake(to, event.big)
			fx.dust(to, 26, 2.0)
			fx.wave(to, Color(1.0, 0.75, 0.4, 0.8), 2.6 if event.big else 1.9)
			Sfx.play("thud", 0.0, 1.0, 0.7 if event.big else 1.0)
			if event.big: Sfx.play("boom", 0.0, -3.0, 0.6)
			stage.shake(1.1 if event.big else 0.45)
			await wait(0.06)
		"bump":
			var dir := direction(event.dir)
			var at := (node.position if node != null else ground(event.at)) + dir * 0.55 + Vector3(0, 0.35, 0)
			fx.hit(at, 2)
			Sfx.play("bump")
			stage.shake(0.32, dir)
			if node is BugActor: node.recoil(-dir)
			var other := node_of(event.other)
			if other is BugActor: other.recoil(dir)
			elif other is Props: other.shake = 1.0
			await wait(0.07)
		"fall":
			if node != null:
				fx.dust(node.position, 16, 1.3)
				Sfx.play("thud")
				stage.shake(0.3)
		"hurt":
			shown_hp[event.id] = event.hp
			if node != null:
				var foe: bool = battle.unit_by_id(event.id).team == battle.foe()
				node.flash(Color(1, 0.9, 0.7) if foe else Color(1, 0.25, 0.1), 1.0)
				hud.popup(node.position + Vector3(0, 1.0, 0), "−%d" % event.amount, Ui.PAPER if foe else Ui.RED, 40 + event.amount * 6)
				fx.hit(node.position + Vector3(0, 0.45, 0), event.amount)
			Sfx.play("hit", 0.12, -3.0, 1.15 - event.amount * 0.12)
			await freeze(0.045 + event.amount * 0.015)
		"die":
			if node != null:
				if event.how == "water":
					fx.splash(Vector3(node.position.x, -0.1, node.position.z))
					Sfx.play("splash")
				elif node is BugActor:
					Sfx.play("crunch")
				elif event.how == "crumble":
					fx.crumble(node.position)
					Sfx.play("crunch", 0.08, -3.0, 0.7)
				var blown: bool = node is BugActor and event.how == "" and event.get("blast", Battle.NO_BLAST) != Battle.NO_BLAST
				if blown:
					fx.shards(node.position + Vector3(0, 0.4, 0), node.coat())
					node.shatter(ground(event.blast))
					Sfx.play("bump", 0.1, -2.0, 0.8)
				else: node.die(event.how)
				views.erase(event.id)
				rings.erase(event.id)
				var unit := battle.unit_by_id(event.id)
				if unit.kind == "cocoon":
					Sfx.play("lose", 0.0, -8.0)
					hud.banner("Kukla zničena", Ui.RED, 1.2)
					stage.shake(0.6)
				elif Defs.HEROES.has(unit.kind):
					# The words wait until the pieces have landed.
					var words := create_tween()
					words.tween_interval(0.7 if blown else 0.0)
					words.tween_callback(func(): hud.banner(("%s na kousky" if blown else "%s vyřazen") % unit.title(), Ui.RED, 1.2))
					stage.shake(0.9 if blown else 0.6)
					if blown: await freeze(0.12)
			await wait(0.09)
		"explode":
			fx.explosion(ground(event.at), "spore" if event.power == 1 else "fire")
			Sfx.play("boom", 0.1, -1.0, 1.0 if event.power == 2 else 1.3)
			stage.shake(0.55)
			await freeze(0.06)
			await wait(0.10)
		"splash": pass
		"bridge":
			if node != null:
				fx.splash(Vector3(node.position.x, -0.1, node.position.z))
				Sfx.play("splash", 0.1, -4.0)
				var tween := create_tween()
				tween.tween_property(node, "position:y", -0.16, 0.25)
				hud.popup(node.position + Vector3(0, 0.8, 0), "Most", Ui.PAPER, 38)
		"stuck":
			if node != null: hud.popup(node.position + Vector3(0, 0.9, 0), "Přilepen", Ui.GOLD, 28)
		"fire":
			if not fires.has(event.at):
				fires[event.at] = fx.fire(ground(event.at))
				Sfx.play("ignite", 0.15, -6.0)
		"douse":
			if fires.has(event.at):
				fires[event.at].queue_free()
				fires.erase(event.at)
		"stun":
			if node != null:
				hud.popup(node.position + Vector3(0, 1.3, 0), "Otřesen", Ui.PAPER, 32)
				node.tremble = 1.0
		"shield":
			if node != null:
				hud.popup(node.position + Vector3(0, 1.0, 0), "Odraženo", Ui.PAPER, 36)
				fx.wave(node.position, Color(1, 0.95, 0.8, 0.7), 1.0)
				Sfx.play("block")
		"blocked":
			if node != null:
				hud.popup(node.position + Vector3(0, 1.0, 0), "Drží", Ui.MUTED, 30)
				Sfx.play("block")
		"molt":
			if node != null:
				hud.banner("Krunýř praskl", Ui.RED, 1.4)
				fx.explosion(node.position + Vector3(0, 0.5, 0), "spore")
				fx.wave(node.position, Color(1, 0.35, 0.15, 0.8), 2.2)
				stage.shake(0.7)
				Sfx.play("ult", 0.0, -1.0, 0.8)
				Sfx.play("crunch", 0.0, 0.0, 0.7)
				await wait(0.7)
		"brace":
			if node != null:
				node.bracing = true
				fx.dust(node.position, 12)
				Sfx.play("block", 0.0, -3.0, 0.8)
				await wait(0.15)
		"chain":
			hud.chain(event.count)
			Sfx.play("chain", 0.0, -3.0, 1.0 + minf(event.count, 8) * 0.06)
			if event.count >= 4:
				stage.shake(0.4)
			await wait(0.22)
		"strike": await play_strike(event, node)
		"emerge":
			var unit := battle.unit_by_id(event.id)
			var born := add_view(unit)
			shown_hp[unit.id] = unit.max_hp
			var to := ground(event.at)
			born.position = to
			born.plant_all()
			fx.dust(to, 26, 1.5)
			Sfx.play("emerge")
			stage.shake(0.25)
			await born.toss(to, 0.9, 0.34 * pace, 0.0).finished
		"block_spawn":
			fx.dust(ground(event.at), 20)
			hud.popup(ground(event.at) + Vector3(0, 0.9, 0), "Zavaleno", Ui.GOLD, 30)
			await wait(0.2)
		"omen":
			fx.dust(ground(event.at), 8, 0.7)
			paint()
		"intent":
			if node != null:
				node.face(event.dir)
				await wait(0.05)
		"phase":
			if event.who == "enemy":
				hud.banner("Nájezd", Ui.RED, 0.75)
				await wait(0.55)
			elif event.who == "duel":
				for unit in battle.team(battle.side):
					if node_of(unit.id) is BugActor: node_of(unit.id).bracing = false
				tint_side()
				hud.banner(turn_line(), Ui.SIDES[battle.side], 1.1)
				await wait(0.7)
			else:
				for unit in battle.team(BugUnit.PLAYER):
					if node_of(unit.id) is BugActor: node_of(unit.id).bracing = false
				hud.banner("Tah %d" % battle.turn if battle.boss else "Tah %d z %d" % [battle.turn, battle.last_turn], Ui.GOLD, 0.8)
				await wait(0.25)
	if following.get("type", "") == "" and event.type == "walk":
		return

func battle_position(id: int, node: Node3D) -> Vector2i:
	return Hex.from_world(Vector2(node.position.x, node.position.z)) if battle.unit_by_id(id) == null else battle.unit_by_id(id).pos

func direction(dir: int) -> Vector3:
	var v := Hex.to_world(Hex.DIRS[posmod(dir, 6)]).normalized()
	return Vector3(v.x, 0, v.y)

## Whoever is drawn on a cell right now; the rules may already have moved it on.
func battle_node_at(cell: Vector2i) -> Node3D:
	for id in views:
		var node := node_of(id)
		if node != null and node.visible and Hex.from_world(Vector2(node.position.x, node.position.z)) == cell: return node
	return null

func battle_node_at_dir(node: Node3D, dir: int) -> Node3D:
	return battle_node_at(Hex.neighbor(Hex.from_world(Vector2(node.position.x, node.position.z)), dir))

## Hit stop: a few frozen frames make impacts readable and heavy.
func freeze(seconds: float) -> void:
	if auto: return
	Engine.time_scale = 0.05
	await get_tree().create_timer(seconds, true, false, true).timeout
	Engine.time_scale = tempo if busy else 1.0

func play_skill(event: Dictionary, node: BugActor) -> void:
	node.face(event.dir)
	if event.ult:
		hud.banner(Defs.SKILLS[event.skill].name, Ui.GOLD, 0.9)
		Sfx.play("ult")
		var before := [stage.focus_target, stage.distance_target, stage.pitch_target, stage.orbit_target]
		node.elytra_target = 1.0
		node.shader_value("glow", 1.0)
		fx.light(node.position + Vector3(0, 1, 0), Color(1, 0.7, 0.3), 7, 5, 0.8)
		stage.look_from(node.position + Vector3(0, 0.4, 0), 10.5, 34.0, before[3] + 12.0)
		await wait(0.75)
		stage.look_from(before[0], before[1], before[2], before[3])
		await wait(0.12)
		node.elytra_target = 0.0
		var fade := create_tween()
		fade.tween_method(func(v): if is_instance_valid(node): node.shader_value("glow", v), 1.0, 0.0, 0.9)
	match event.skill:
		"horn":
			node.strike("ram")
			await wait(0.22)
		"flip":
			node.strike("flip")
			await wait(0.24)
		"harpoon":
			node.strike("ram")
			await wait(0.20)
		"goo":
			node.strike("ram")
			await wait(0.18)
		"roll_ball", "avalanche", "heap":
			await wait(0.10)
		"surge":
			node.strike("sweep")
			await wait(0.24)
		"snap":
			node.strike("snap")
			await wait(0.24)
			fx.click(node.position + direction(event.dir) * 0.7 + Vector3(0, 0.3, 0))
			Sfx.play("block", 0.0, 1.0, 1.7)
			var thrown := battle_node_at_dir(node, event.dir)
			if thrown != null: fx.trail(thrown, Color(1.0, 0.72, 0.36, 0.5), 0.7 * pace, 0.3, true)
			stage.shake(0.35, direction(event.dir))
		"vortex":
			Sfx.play("splash", 0.0, 0.0, 0.7)
			var prey := battle.team(battle.foe()).size()
			# The water lies at the feet of whoever stands lowest; higher cells stay islands.
			var level := node.position.y
			for other in battle.team(battle.foe()):
				var one := node_of(other.id)
				if one != null and one.position.distance_to(node.position) < 5.4: level = minf(level, one.position.y)
			fx.whirlpool(Vector3(node.position.x, maxf(level, 0.0), node.position.z), 5.2, (1.5 + prey * 0.25) * pace)
			node.strike("spin")
			stage.shake(0.35)
			await wait(0.5)
		"balm":
			node.elytra_target = 1.0
			await wait(0.12)
			var patient := battle_node_at_dir(node, event.dir)
			if patient != null: fx.balm(node.position + Vector3(0, 0.6, 0), patient.position + Vector3(0, 0.5, 0), 0.5 * pace)
			await wait(0.42)
			node.elytra_target = 0.0
		"swarm":
			Sfx.play("buzz", 0.05, -4.0, 1.4)
			for ally in battle.team(battle.side):
				var one := node_of(ally.id)
				if one != null: fx.swarm(one.position, node.coat(), 2.1 * pace)
			await wait(0.7)
		"grab", "crush":
			node.strike("jaws")
			await wait(0.24)
		"spray":
			node.strike("spray")
			await wait(0.22)
		"lob", "bigbang":
			node.strike("spray")
			await wait(0.24)
		"whirl":
			var tween := create_tween()
			tween.tween_property(node, "yaw", node.yaw + TAU * 2.0, 0.42 * pace)
			node.yaw_target = node.yaw
			Sfx.play("whoosh", 0.0, 0.0, 0.8)
			await wait(0.2)
			fx.wave(node.position, Color(1, 0.8, 0.4, 0.8), 2.4)
			stage.shake(0.4)
		"blur":
			fx.wave(node.position, Color(0.4, 1.0, 0.6, 0.8), 4.0, 0.5)
			Sfx.play("whoosh", 0.0, 0.0, 1.4)
			node.strike("ram")
			await wait(0.2)

func play_strike(event: Dictionary, node: BugActor) -> void:
	if node == null: return
	node.face(event.dir)
	await wait(0.32)      # time to see who is about to strike
	match event.kind:
		"bite", "slam":
			node.strike("jaws" if event.kind == "bite" else "ram")
			await wait(0.22)
		"sting":
			node.strike("sting")
			Sfx.play("buzz", 0.1, -6.0)
			await wait(0.27)
		"scythe":
			node.strike("scythe")
			await wait(0.26)
			Sfx.play("slash")
			fx.wave(node.position + direction(event.dir) * 0.8, Color(1, 0.4, 0.5, 0.7), 1.8, 0.25)
			stage.shake(0.4)
		"shot":
			if not event.cells.is_empty():
				var to := ground(event.cells[-1]) + Vector3(0, 0.45, 0)
				var from := node.position + direction(event.dir) * 0.6 + Vector3(0, 0.4, 0)
				node.strike("ram")
				await wait(0.18)
				Sfx.play("spit")
				var time := clampf(from.distance_to(to) * 0.045, 0.1, 0.4)
				fx.dart(from, to, time * pace)
				await wait(time)
		"blast":
			node.tremble = 1.0
			node.flash(Color(1, 0.3, 0.1), 1.0)
			Sfx.play("ignite")
			await wait(0.28)
