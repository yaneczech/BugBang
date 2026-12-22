extends Node
## Starts the original side-view prototype at the resolution it was drawn for.
func _ready() -> void:
	get_window().content_scale_size = Vector2i(1080, 700)
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	add_child(load("res://main.tscn").instantiate())
