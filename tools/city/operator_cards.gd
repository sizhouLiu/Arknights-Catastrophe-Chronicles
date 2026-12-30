extends SceneTree

# Run with the real renderer (not --headless) from a project copy:
#   godot --path <copy> --script res://tools/city/operator_cards.gd
# Writes one bust portrait per operator, in GLB number order, to assets/ui/operator_cards.png.
const Model := preload("res://scripts/art/operator_model.gd")
const CELL := Vector2i(160, 200)

func _initialize() -> void:
	_render.call_deferred()

func _render() -> void:
	var view := SubViewport.new()
	view.size = CELL * 2
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = .66
	view.add_child(camera)
	camera.current = true
	var sheet := Image.create(CELL.x * 20, CELL.y, false, Image.FORMAT_RGBA8)
	for id in range(1, 21):
		var model := Model.new()
		view.add_child(model)
		model.setup(id, 1.0)
		var box: AABB = model.body.global_transform * model.body.get_aabb()
		var center := Vector3(box.get_center().x, box.end.y - .3, box.get_center().z)
		camera.look_at_from_position(center + Vector3(-.32, .08, 3), center)
		for frame in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, CELL), Vector2i((id - 1) * CELL.x, 0))
		model.free()
	quit(sheet.save_png("res://assets/ui/operator_cards.png"))
