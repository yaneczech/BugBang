extends RefCounted

const PANEL := Color("#172529")
const BORDER := Color("#385057")
const TEXT := Color("#f1e7cf")
const MUTED := Color("#a5b8b7")
const GOLD := Color("#ffc547")

static func panel(fill: Color, outline: Color, width: int = 1, radius: int = 6) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style

static func create() -> Theme:
	var skin := Theme.new()
	var typeface := SystemFont.new()
	typeface.font_names = PackedStringArray(["Avenir Next", "DejaVu Sans"])
	skin.default_font = typeface
	skin.default_font_size = 16
	skin.set_color("font_color", "Button", TEXT)
	skin.set_color("font_hover_color", "Button", Color.WHITE)
	skin.set_color("font_pressed_color", "Button", GOLD)
	skin.set_color("font_disabled_color", "Button", Color("#7d918f"))
	skin.set_stylebox("normal", "Button", panel(Color("#213236"), BORDER))
	skin.set_stylebox("hover", "Button", panel(Color("#30464a"), GOLD))
	skin.set_stylebox("pressed", "Button", panel(Color("#394845"), GOLD))
	skin.set_stylebox("disabled", "Button", panel(Color("#1b272a"), Color("#2a3a3e")))
	skin.set_stylebox("panel", "TooltipPanel", panel(PANEL, BORDER))
	skin.set_color("font_color", "TooltipLabel", TEXT)
	return skin

static func emphasize(button: Button, color: Color) -> void:
	button.add_theme_stylebox_override("normal", panel(color, color))
	button.add_theme_stylebox_override("hover", panel(color.lightened(0.20), Color.WHITE))
	button.add_theme_stylebox_override("pressed", panel(color.darkened(0.18), color))
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, Color("#162125"))

static func clear_emphasis(button: Button) -> void:
	for state in ["normal", "hover", "pressed"]:
		button.remove_theme_stylebox_override(state)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.remove_theme_color_override(state)
