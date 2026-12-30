extends Node

## Pause the match for inspection. Camera and selection are restored on exit.
var game
var shot := -1
var saved_pose: Transform3D
var saved_fov: float
var origin: Vector3

func _ready() -> void:
	game = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	origin = game.grid_map.cell_to_world(game.level.points[0])
	# Steel-blue skylight separates the shaded streets from sunlit rooflines.
	game._atmosphere.ambient_light_color = Color("94b6dd")
	game._atmosphere.ambient_light_energy = .56
	game._atmosphere.fog_light_color = Color("a6afbb")
	game._atmosphere.background_color = Color("bfc5cf")
	game.get_node("Sun").light_color = Color("ffd5a3")

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if shot < 0:
		if event.keycode != KEY_F4 or not game.can_process() or game.match_finished:
			return
		get_viewport().set_input_as_handled()
		saved_pose = game.camera.transform
		saved_fov = game.camera.fov
		game._cancel_drag()
		game._pan = false
		game._edge_pointer = Vector2(-1,-1)
		game.process_mode = Node.PROCESS_MODE_DISABLED
		game.get_node("Interface").hide()
		game.building_preview.hide()
		for actor in game.selected_units:
			actor.set_selected(false)
		_show(0)
		return
	get_viewport().set_input_as_handled()
	match event.keycode:
		KEY_F4, KEY_ESCAPE:
			game.center_view(game._focus)
			game.camera.transform = saved_pose
			game.camera.fov = saved_fov
			game.process_mode = Node.PROCESS_MODE_INHERIT
			game.get_node("Interface").show()
			for actor in game.selected_units:
				actor.set_selected(true)
			shot = -1
		KEY_LEFT:
			_show(posmod(shot-1,4))
		KEY_RIGHT, KEY_SPACE:
			_show((shot+1)%4)

func _show(index: int) -> void:
	shot = index
	match index:
		0:
			_aim(origin+Vector3(5,1,-5),Vector3(-12,17,25),45)
		1:
			_aim(Vector3(-65,6.4,-2),Vector3(-8,3.5,17),43)
		2:
			var point: Vector3 = game.headquarters.position if game.headquarters else origin
			_aim(point+Vector3.UP*1.17,Vector3(-4,4.18,7.31),36)
		3:
			_aim(Vector3(0,1.1,0),Vector3(-27,21,6),46)

func _aim(point: Vector3, offset: Vector3, angle: float) -> void:
	game._atmosphere.fog_depth_begin = 30.0
	game._atmosphere.fog_depth_end = 106.0
	game.camera.look_at_from_position(point+offset,point,Vector3.UP)
	game.camera.fov = angle
