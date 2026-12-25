extends SceneTree
## Draws the icon of the application: Nosorožík on yellow enamel.
## Godot --path . -s res://game/source/build_icon.gd
class Face extends Control:
	func _draw() -> void:
		Ui.fill(self, Rect2(100, 112, 824, 824), Color(0, 0, 0, 0.28), 186)
		Ui.fill(self, Rect2(100, 100, 824, 824), Ui.GOLD, 186)
		Ui.fill(self, Rect2(126, 126, 772, 772), Color(0, 0, 0, 0), 160, 7.0, Color(Ui.INK, 0.5))
		var bug := Portraits.of("rhino")
		draw_texture_rect(bug, Rect2(512 - 490, 512 - 500, 980, 980), false)
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var portraits := Portraits.new()
	root.add_child(portraits)
	await portraits.build()
	var view := SubViewport.new()
	view.size = Vector2i(1024, 1024); view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var face := Face.new(); face.size = Vector2(1024, 1024)
	view.add_child(face)
	for i in 4: await process_frame
	RenderingServer.force_draw(false)
	view.get_texture().get_image().save_png("res://game/assets/icon.png")
	quit()
