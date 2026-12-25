extends Node
## Game flow: menu -> team -> map -> battle/workshop -> reward -> ... -> result.

var run: Run
var scene: Node
var layer := CanvasLayer.new()
var curtain := ColorRect.new()
var counter := Counter.new()
var overlay: Control
var battle_view: BattleView
var link: Link
var side := 0                       # my side online
var picks: Array = [null, null]
var inbox: Array[Dictionary] = []   # commands that arrived before the board was up
var swapping := false
var cpu := -1                       # level of the computer in a duel
var settings := {"music": 0.7, "sound": 0.9, "tempo": 0.75, "coached": false, "coached_duel": false, "coached_puzzle": false, "puzzles": {},
	"hard": 0, "open": Defs.LEVELS_OPEN, "rival": 0}
static var SETTINGS: String:
	get: return "user://%snastaveni.json" % ("test_" if OS.has_environment("BUGBANG_TEST") else "")

## A match on this computer is written down after every action, so closing the game never loses it.
static var MATCH: String:
	get: return "user://%szapas.dat" % ("test_" if OS.has_environment("BUGBANG_TEST") else "")

func _ready() -> void:
	add_child(Sfx.new())
	add_child(Pace.new())
	get_viewport().canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	load_settings()
	layer.layer = 50
	add_child(layer)
	counter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(counter)
	curtain.color = Color("0b0a08")
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(curtain)
	var portraits := Portraits.new()
	add_child(portraits)
	await portraits.build()
	Sfx.background("ambience")
	show_menu()

## Volumes, speed and picture as they were made; progress and stars stay.
func default_settings() -> void:
	settings.merge({"music": 0.7, "sound": 0.9, "tempo": 0.75}, true)
	settings.merge(Graphics.DEFAULTS, true)
	apply_settings()
	Graphics.frame(get_window())

func load_settings() -> void:
	if FileAccess.file_exists(SETTINGS):
		var data = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS))
		if data is Dictionary: settings.merge(data, true)
	apply_settings()
	if Graphics.now.full == 1: Graphics.frame(get_window())

func apply_settings() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Hudba"), linear_to_db(maxf(0.0001, settings.music)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Zvuky"), linear_to_db(maxf(0.0001, settings.sound)))
	if battle_view != null: battle_view.tempo = settings.tempo
	Graphics.read(settings)
	Graphics.apply(get_tree())
	counter.visible = Graphics.now.counter == 1
	var file := FileAccess.open(SETTINGS, FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify(settings))

func swap_scene(make: Callable) -> void:
	while swapping: await get_tree().process_frame
	swapping = true
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(curtain, "color:a", 1.0, 0.22)
	await tween.finished
	if scene != null:
		scene.queue_free()
		await get_tree().process_frame
	Engine.time_scale = 1.0
	battle_view = null
	scene = make.call()
	for i in 3: await get_tree().process_frame
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	create_tween().tween_property(curtain, "color:a", 0.0, 0.45)
	swapping = false

func screen(control: Control) -> Control:
	var holder := CanvasLayer.new()
	add_child(holder)
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(control)
	control.tree_exited.connect(holder.queue_free)
	return control

func show_menu() -> void:
	drop_link()
	cpu = -1
	Sfx.tune("music_menu")
	swap_scene(func():
		var menu := MenuScreen.new()
		menu.saved = Run.resume()
		menu.saved_duel = not saved_match().is_empty()
		menu.resume_duel.connect(resume_match)
		menu.puzzles.connect(show_puzzles)
		add_child(menu)
		menu.start.connect(show_team)
		menu.duel.connect(show_pick.bind(0))
		menu.online.connect(show_lobby)
		menu.rival.connect(show_rival)
		menu.resume.connect(func(): run = Run.resume(); show_map())
		menu.settings.connect(show_pause.bind(true))
		return menu)

func show_team() -> void:
	swap_scene(func():
		var team := TeamScreen.new()
		team.levels = Defs.LEVELS
		team.open_levels = clampi(int(settings.open), 1, Defs.LEVELS.size())
		team.level = clampi(int(settings.hard), 0, team.open_levels - 1)
		team.back.connect(show_menu)
		team.chosen.connect(func(kinds: Array):
			settings.hard = team.level
			apply_settings()
			randomize()
			run = Run.start(kinds, randi_range(1, 999999), team.level)
			run.save()
			show_map())
		return screen(team))

# --- match of two players ----------------------------------------------------

## One computer: the players pick one after another.
func show_pick(who: int) -> void:
	Sfx.tune("music_menu")
	swap_scene(func():
		var team := TeamScreen.new()
		team.who = who
		team.back.connect(show_menu if who == 0 else show_pick.bind(0))
		team.chosen.connect(func(kinds: Array):
			picks[who] = kinds
			if who == 0: show_pick(1)
			else: show_duel(new_duel()))
		return screen(team))

## A match against the computer: the person picks a team and how good the rival is.
func show_rival() -> void:
	Sfx.tune("music_menu")
	swap_scene(func():
		var team := TeamScreen.new()
		team.who = 0
		team.mine = true
		team.levels = Defs.RIVALS
		team.level = clampi(int(settings.rival), 0, Defs.RIVALS.size() - 1)
		team.back.connect(show_menu)
		team.chosen.connect(func(kinds: Array):
			settings.rival = team.level
			apply_settings()
			cpu = team.level
			var pool: Array = Defs.HEROES.keys()
			pool.shuffle()
			picks = [kinds, pool.slice(0, 3)]
			show_duel(new_duel()))
		return screen(team))

func new_duel() -> Dictionary:
	randomize()
	var biome: String = Defs.BIOMES[randi() % Defs.BIOMES.size()].id
	return {"battle": LevelGen.duel(biome, randi_range(1, 999999), picks[0], picks[1]), "biome": biome, "seed": randi_range(1, 999999)}

func keep_match(setup: Dictionary) -> void:
	if battle_view == null or link != null or not battle_view.battle.versus: return
	var file := FileAccess.open(MATCH, FileAccess.WRITE)
	if file != null: file.store_var({"battle": battle_view.battle.pack(), "biome": setup.biome, "seed": setup.seed, "cpu": cpu})

func forget_match() -> void:
	if FileAccess.file_exists(MATCH): DirAccess.remove_absolute(ProjectSettings.globalize_path(MATCH))

## Empty when there is no match, or none that makes sense.
func saved_match() -> Dictionary:
	if not FileAccess.file_exists(MATCH): return {}
	var file := FileAccess.open(MATCH, FileAccess.READ)
	var data = file.get_var() if file != null and file.get_length() > 8 else null
	if not data is Dictionary or not data.get("battle") is Dictionary or not data.get("seed") is int or not data.get("cpu") is int \
			or not Defs.BIOMES.any(func(b): return b.id == data.get("biome")): return {}
	var battle := Battle.unpack(data.battle)
	if battle == null or data.cpu >= Defs.RIVALS.size(): return {}
	data.battle = battle
	return data

func resume_match() -> void:
	var data := saved_match()
	if data.is_empty(): return
	cpu = data.cpu
	show_duel(data)

func show_duel(setup: Dictionary) -> void:
	Sfx.tune("music_battle", -11.0)
	picks = [null, null]
	inbox.clear()
	swap_scene(func():
		var view := BattleView.new()
		add_child(view)
		if link != null:
			view.link = link
			view.my_side = side
		view.cpu = cpu
		battle_view = view
		view.tempo = settings.tempo
		view.setup(setup.battle, setup.biome, setup.seed)
		if not settings.coached_duel: teach(view, "coached_duel", BattleHud.LESSONS_DUEL)
		view.remote.append_array(inbox)
		inbox.clear()
		view.finished.connect(show_duel_result)
		if link == null:
			view.changed.connect(keep_match.bind(setup))
			keep_match(setup)
		return view)

func show_duel_result(battle: Battle) -> void:
	if link == null: forget_match()
	swap_scene(func():
		var result := DuelScreen.new()
		result.battle = battle
		if link != null: result.mine = side
		if cpu >= 0:
			result.mine = 0
			result.rival = Defs.RIVALS[cpu].name
		result.done.connect(show_menu)
		result.again.connect(func():
			if cpu >= 0: show_rival()
			elif result.mine < 0: show_pick(0)
			elif link != null: show_online_pick()
			else: show_lobby())
		return screen(result))

func make_link() -> void:
	drop_link()
	link = Link.new()
	link.name = "Link"
	add_child(link, true)
	link.got.connect(heard)
	link.lost.connect(parted)

func drop_link() -> void:
	picks = [null, null]
	if link == null: return
	var old := link
	link = null
	remove_child(old)
	old.queue_free()

func show_lobby(note := "") -> void:
	drop_link()
	swap_scene(func():
		var lobby := LobbyScreen.new()
		lobby.app = self
		lobby.say(note, note != "")
		lobby.back.connect(show_menu)
		lobby.ready_to_pick.connect(show_online_pick)
		return screen(lobby))

func show_online_pick() -> void:
	side = 0 if link.hosting else 1
	swap_scene(func():
		var team := TeamScreen.new()
		team.who = side
		team.mine = true
		team.back.connect(show_menu)
		team.chosen.connect(func(kinds: Array):
			if link == null: return
			team.waiting = true
			picks[side] = kinds
			link.send({"t": "pick", "kinds": kinds})
			open_match())
		return screen(team))

## The host draws the board once both teams are known.
func open_match() -> void:
	if not link.hosting or picks[0] == null or picks[1] == null: return
	var setup := new_duel()
	link.send({"t": "start", "battle": setup.battle.pack(), "biome": setup.biome, "seed": setup.seed})
	show_duel(setup)

func heard(message: Dictionary) -> void:
	match message.t:
		"pick":
			var kinds = message.get("kinds")
			if not (kinds is Array and kinds.size() == 3 and kinds.all(func(k): return Defs.HEROES.has(k) and kinds.count(k) == 1)):
				link.fail("Soupeř poslal neplatnou sestavu.")
				return
			picks[1 - (0 if link.hosting else 1)] = kinds
			open_match()
		"start":
			var battle: Battle = Battle.unpack(message.battle) if message.get("battle") is Dictionary else null
			if link.hosting or picks[side] == null or battle == null or not message.get("seed") is int \
					or not Defs.BIOMES.any(func(b): return b.id == message.get("biome")):
				link.fail("Zápas se nepodařilo otevřít.")
				return
			show_duel({"battle": battle, "biome": message.biome, "seed": message.seed})
		"move", "skill", "undo", "end":
			if battle_view != null and battle_view.link == link: battle_view.remote.append(message)
			else: inbox.append(message)

func parted(why: String) -> void:
	if scene is LobbyScreen and not swapping: return   # the lobby shows it itself
	if scene is DuelScreen or (battle_view != null and battle_view.over):
		if scene is DuelScreen: scene.note = why
		drop_link.call_deferred()
		return
	if overlay != null:
		overlay.queue_free()
		overlay = null
	show_lobby.call_deferred(why)

# --- puzzles -----------------------------------------------------------------

## `solved` is the puzzle that was just won, `used` what it took.
func show_puzzles(solved := -1, used := 0) -> void:
	Sfx.tune("music_menu")
	swap_scene(func():
		var book := PuzzleScreen.new()
		book.best = settings.puzzles
		book.solved = solved
		book.used = used
		book.back.connect(show_menu)
		book.play.connect(show_puzzle)
		return screen(book))

func show_puzzle(index: int) -> void:
	if swapping: return
	Sfx.tune("music_battle", -11.0)
	swap_scene(func():
		var view := BattleView.new()
		add_child(view)
		battle_view = view
		view.tempo = settings.tempo
		view.riddle = Puzzles.LIST[index]
		view.setup(Puzzles.make(index), Puzzles.LIST[index].biome, 40 + index)
		view.retry.connect(show_puzzle.bind(index))
		view.finished.connect(after_puzzle.bind(index))
		if not settings.coached_puzzle: teach(view, "coached_puzzle", BattleHud.LESSONS_PUZZLE)
		return view)

func after_puzzle(battle: Battle, index: int) -> void:
	if battle.outcome != "win":
		show_puzzle(index)
		return
	var riddle: Dictionary = Puzzles.LIST[index]
	var used: int = riddle.ap - battle.ap
	settings.puzzles[riddle.id] = mini(used, int(settings.puzzles.get(riddle.id, 99)))
	apply_settings()
	show_puzzles(index, used)

# --- campaign ----------------------------------------------------------------

func show_map() -> void:
	Sfx.tune("music_menu")
	swap_scene(func():
		var map := MapScreen.new()
		map.run = run
		map.back.connect(show_menu)
		map.travel.connect(enter_node)
		return screen(map))

func enter_node(id: int) -> void:
	# The save keeps the previous position until the stop is finished, so
	# quitting mid-battle returns to the map instead of skipping the fight.
	run.current = id
	if run.nodes[id].type == "workshop":
		show_workshop(true)
	else:
		show_battle()

func show_battle() -> void:
	Sfx.tune("music_boss" if run.nodes[run.current].type == "boss" else "music_battle", -11.0)
	swap_scene(func():
		var view := BattleView.new()
		add_child(view)
		battle_view = view
		var node: Dictionary = run.nodes[run.current]
		view.tempo = settings.tempo
		view.setup(run.make_battle(), node.biome, node.seed)
		view.finished.connect(after_battle)
		if not settings.coached:
			teach(view, "coached", BattleHud.LESSONS)
		return view)

func teach(view: BattleView, key: String, lessons: Array) -> void:
	view.hud.teach(lessons)
	view.go_home()
	view.hud.taught.connect(func():
		settings[key] = true
		apply_settings()
		view.go_home())

func after_battle(battle: Battle) -> void:
	var prize := run.settle_battle(battle)
	if run.finished != "":
		Run.forget()
		var before := int(settings.open)
		if run.finished == "win": settings.open = mini(Defs.LEVELS.size(), maxi(before, run.hard + 2))
		apply_settings()
		show_result(battle, Defs.LEVELS[settings.open - 1].name if settings.open > before else "")
		return
	run.save()
	swap_scene(func():
		var reward := WorkshopScreen.new()
		reward.run = run
		reward.prize = prize
		reward.done.connect(func(): run.save(); show_map())
		return screen(reward))

func show_workshop(_stop: bool) -> void:
	swap_scene(func():
		var shop := WorkshopScreen.new()
		shop.run = run
		shop.done.connect(func(): run.save(); show_map())
		return screen(shop))

func show_result(battle: Battle, opened := "") -> void:
	swap_scene(func():
		var result := ResultScreen.new()
		result.run = run
		result.opened = opened
		result.lost_all = battle.cocoons().is_empty()
		result.done.connect(show_menu)
		result.again.connect(show_team)
		return screen(result))

func show_pause(menu := false) -> void:
	if overlay != null: return
	if battle_view != null:
		battle_view.paused = true
		battle_view.hud.visible = false
	var pause := PauseScreen.new()
	pause.app = self
	pause.in_menu = menu
	pause.duel = battle_view != null and battle_view.battle.versus
	pause.online = link != null
	pause.cpu = cpu >= 0
	pause.puzzle = battle_view != null and battle_view.battle.puzzle
	pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(pause)
	layer.move_child(pause, 0)
	overlay = pause
	pause.closed.connect(func():
		overlay.queue_free()
		overlay = null
		if battle_view != null:
			battle_view.paused = false
			battle_view.hud.visible = true)
	pause.quit_run.connect(func():
		overlay.queue_free()
		overlay = null
		if battle_view != null and battle_view.battle.puzzle: show_puzzles()
		else: show_menu())

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo(): return
	if event.physical_keycode == KEY_F11:
		settings.full = 0 if get_window().mode == Window.MODE_FULLSCREEN else 1
		apply_settings()
		Graphics.frame(get_window())
		if overlay is PauseScreen and overlay.tab == 0: overlay.open(0)
	elif event.physical_keycode == KEY_ESCAPE:
		if overlay != null:
			overlay.closed.emit()
		elif battle_view != null and battle_view.skill != "":
			battle_view.cancel()
		elif battle_view != null:
			show_pause()

## Frames of the last second, small in the corner.
class Counter extends Control:
	func _process(_delta: float) -> void:
		if visible: queue_redraw()
	func _draw() -> void:
		Ui.floating(self, Vector2(size.x - 62, 34), "%d sn./s" % Engine.get_frames_per_second(), 20, Ui.PAPER, "bold")
