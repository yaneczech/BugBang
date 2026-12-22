class_name Sfx
extends Node
## Tiny sound bank: Sfx.play("hit"). Silently ignores missing files.

static var me: Sfx
var players: Array[AudioStreamPlayer] = []
var bank := {}
var music := AudioStreamPlayer.new()
var ambience := AudioStreamPlayer.new()
var next := 0

func _enter_tree() -> void:
	me = self
	for label in ["Hudba", "Zvuky"]:
		if AudioServer.get_bus_index(label) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, label)
	for i in 16:
		var p := AudioStreamPlayer.new()
		p.bus = "Zvuky"
		add_child(p)
		players.append(p)
	music.bus = "Hudba"
	ambience.bus = "Hudba"
	add_child(music)
	add_child(ambience)

func _exit_tree() -> void:
	if me == self:
		me = null

static func stream(label: String) -> AudioStream:
	if me == null: return null
	if not me.bank.has(label):
		var path := "res://game/assets/audio/%s.wav" % label
		me.bank[label] = load(path) if ResourceLoader.exists(path) else null
	return me.bank[label]

static func play(label: String, vary := 0.08, volume := 0.0, pitch := 1.0) -> void:
	var s := stream(label)
	if s == null: return
	var p := me.players[me.next]
	me.next = (me.next + 1) % me.players.size()
	p.stream = s
	p.volume_db = volume
	p.pitch_scale = pitch * randf_range(1.0 - vary, 1.0 + vary)
	p.play()

static func tune(label: String, volume := -10.0) -> void:
	var s := stream(label)
	if s == null or (me.music.stream == s and me.music.playing): return
	if s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
	var tween := me.create_tween()
	tween.tween_property(me.music, "volume_db", -50.0, 0.5 if me.music.playing else 0.01)
	tween.tween_callback(func(): me.music.stream = s; me.music.play())
	tween.tween_property(me.music, "volume_db", volume, 1.2)

static func background(label: String, volume := -14.0) -> void:
	var s := stream(label)
	if s == null or me.ambience.playing: return
	if s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
	me.ambience.stream = s
	me.ambience.volume_db = volume
	me.ambience.play()
