class_name Graphics
extends RefCounted
## What the player chose about the picture, and how it reaches the engine.

const KEYS := ["shadows", "edges", "corners", "blur"]
## Presets in the order of KEYS: shadows 0..2, edges 0..2, corners and blur 0..1.
const LEVELS := [[1, 0, 0, 0], [1, 1, 1, 1], [2, 2, 1, 1]]
const DEFAULTS := {"shadows": 2, "edges": 2, "corners": 1, "blur": 1, "sharp": 0, "fps": 0, "full": 0, "counter": 0, "shaking": 2}
const LIMITS := {"shadows": 2, "edges": 2, "corners": 1, "blur": 1, "sharp": 3, "fps": 2, "full": 1, "counter": 1, "shaking": 2}
const SCALES := [0.0, 1.0, 0.75, 0.5]      # 0 leaves the choice to Pace
const CAPS := [0, 60, 30]
static var now := DEFAULTS.duplicate()

## Takes only what makes sense; a damaged file falls back to the defaults.
static func read(settings: Dictionary) -> void:
	for key in DEFAULTS:
		var value = settings.get(key)
		now[key] = clampi(int(value), 0, LIMITS[key]) if value is float or value is int else DEFAULTS[key]
		settings[key] = now[key]

## Which preset the choices make; LEVELS.size() means a mix of one's own.
static func level() -> int:
	var found := LEVELS.find(KEYS.map(func(k): return now[k]))
	return LEVELS.size() if found < 0 else found

static func cap() -> int: return CAPS[now.fps]

static func apply(tree: SceneTree) -> void:
	tree.root.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][now.edges]
	RenderingServer.directional_shadow_atlas_set_size(4096 if now.shadows == 2 else 2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if now.shadows == 2 else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	Engine.max_fps = cap()
	tree.call_group("graphics", "refine")

## The window follows only a change of this one choice, never the others.
static func frame(window: Window) -> void:
	var wish := Window.MODE_FULLSCREEN if now.full == 1 else Window.MODE_WINDOWED
	if (window.mode == Window.MODE_FULLSCREEN) != (now.full == 1): window.mode = wish
