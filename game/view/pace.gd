class_name Pace
extends Node
## Keeps the game smooth on any display: the 3D picture gets as many pixels as the
## graphics card can draw in time. Type and buttons always stay at full resolution.

const STEPS := [1.0, 0.88, 0.77, 0.67, 0.58]
const SLOW := 13.0       # ms of the graphics card a frame; 60 frames need less than 16.6
const FAST := 6.5        # so much room that one step up surely fits
const PIXELS := 5.0e6    # where a new window starts, before anything is measured
const WINDOW := 45
var step := 0
var times: Array[float] = []
var wait := 0.0

func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	get_tree().root.size_changed.connect(fit)
	add_to_group("graphics")
	fit()

var chosen := 0.0         # a sharpness the player asked for; 0 is up to us

func refine() -> void:
	var wish: float = Graphics.SCALES[Graphics.now.sharp]
	if is_equal_approx(wish, chosen): return
	chosen = wish
	fit()

func fit() -> void:
	var size := get_tree().root.size
	step = 0
	while step < STEPS.size() - 1 and size.x * size.y * STEPS[step] * STEPS[step] > PIXELS: step += 1
	apply()

func apply() -> void:
	get_viewport().scaling_3d_scale = chosen if chosen > 0.0 else STEPS[step]
	times.clear()
	wait = 1.0

## The median decides, so one slow frame changes nothing.
func judge(ms: float) -> void:
	times.append(ms)
	if times.size() < WINDOW: return
	times.sort()
	var usual := times[WINDOW / 2]
	times.clear()
	var ease_off := 2.0 if Graphics.cap() == 30 else 1.0      # half the frames, twice the time
	if usual > SLOW * ease_off and step < STEPS.size() - 1: step += 1
	elif usual < FAST * ease_off and usual > 0.0 and step > 0: step -= 1
	else: return
	apply()

func _process(delta: float) -> void:
	if chosen > 0.0: return
	if wait > 0.0:
		wait -= delta
		return
	judge(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))

func _notification(what: int) -> void:
	# In the background the game leaves the computer to others.
	if OS.has_environment("BUGBANG_TEST"): return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: Engine.max_fps = 30
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN: Engine.max_fps = Graphics.cap()
