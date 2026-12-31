extends SceneTree

# Run with the actual renderer, not --headless. Each column follows the HQ plan order.
func _initialize() -> void:
	_render.call_deferred()

func _render() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(256,256)
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-34,0)
	view.add_child(sun)
	var plans := preload("res://scripts/rts/early_prototype.gd").PLANS
	var result := Image.create(128*plans.size(),128,false,Image.FORMAT_RGBA8)
	for i in plans.size():
		var model := IndustrialModels.new()
		view.add_child(model)
		model.structure(plans[i])
		model.get_node("Contact").hide()
		var aim: Vector3 = Vector3.UP * model.get_child(0).get_aabb().end.y*.38
		camera.look_at_from_position(aim+Vector3(-7,9,11),aim)
		camera.size = 2.86 * plans[i].footprint.x
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(128,128,Image.INTERPOLATE_LANCZOS)
		result.blit_rect(image,Rect2i(0,0,128,128),Vector2i(128*i,0))
		model.free()
	quit(result.save_png("res://assets/ui/outposts.png"))
