extends "res://tests/battle_smoke.gd"

## Run in a disposable project copy, with the same guard as campaign_smoke.gd.
var hub

func _click_ui(point: Vector2) -> void:
	var pixel: Vector2 = hub.ui.get_global_transform_with_canvas()*point
	var m := InputEventMouseMotion.new()
	m.position = pixel
	m.global_position = pixel
	root.push_input(m,true)
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = pixel
		e.global_position = pixel
		e.pressed = down
		e.button_index = MOUSE_BUTTON_LEFT
		root.push_input(e,true)
	await _frames(6)

func _panel():
	return hub.ui.get_node("CommandDeck")

func _tap(id: String) -> void:
	var button: Button = _panel().get_node(id)
	await _click_ui(button.get_rect().get_center())

func _back() -> void:
	_key(KEY_ESCAPE)
	await _frames(6)
	_check(hub.page=="home", "Back to bridge")

func _inspect() -> void:
	var room = hub.stage.bridge_scene
	_check(is_instance_valid(room) and not hub.stage._actor,"Live 3D compartment, no portrait")
	var before: Transform3D = room.lens.transform
	var fov: float = room.lens.fov
	var event := InputEventMouseButton.new()
	event.position = Vector2(620,340)
	event.pressed = true
	event.button_index = MOUSE_BUTTON_WHEEL_UP
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	root.push_input(event,true)
	var move := InputEventMouseMotion.new()
	move.position = Vector2(721,350)
	move.relative = Vector2(101,10)
	move.button_mask = MOUSE_BUTTON_MASK_RIGHT
	root.push_input(move,true)
	event.pressed = false
	root.push_input(event,true)
	await _frames(18)
	_check(not before.is_equal_approx(room.lens.transform),"Right drag moves camera")
	_check(room.lens.fov<fov or room.lens.position.distance_to(before.origin)>.2,"Wheel changes framing")
	event.button_index = MOUSE_BUTTON_MIDDLE
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)
	await _frames(30)

func _run() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("PlayCheck"):
		push_error("Use a temporary project copy with config/name=PlayCheck<unique suffix>")
		quit(2)
		return
	change_scene_to_file("res://scenes/intro.tscn")
	await scene_changed
	await _frames(210)
	hub=current_scene
	var meta=hub.meta
	_check(hub.page=="home" and not hub.stage._actor,"Empty bridge from intro")
	await _inspect()
	await _tap("ChartTable")
	_check(hub.page=="map","Hologram opens map")
	await _back()
	await _tap("Map")
	_check(hub.page=="map","Map marker")
	await _back()
	await _tap("Door")
	_check(hub.page=="base","Door leads into base")
	await _back()
	await _tap("Deck_armory")
	_check(hub.area=="armory" and get_nodes_in_group(&"combat_units").is_empty(),"Showroom has no combat units")
	await _inspect()
	_check(not _panel().has_node("Research"),"No factory shortcut in armory")
	for removed in ["factory", "training"]:
		_check(not _panel().has_node("Deck_"+removed),"Removed tab: "+removed)
		hub._room(removed)
		_check(hub.area=="armory","Removed routes stay closed")
	await _tap("Deck_ship")
	for key in ["factory", "training"]:
		_check(_panel().info_panel.has_node("Line_"+key),"Keep output upgrades: "+key)
	for id in ["ship","dorm","power","manufacture","trade"]:
		await _tap("Deck_"+id)
		_check(hub.page=="base" and hub.area==id and not hub.stage._actor,"Room: "+id)
		if id=="manufacture":
			await _inspect()
			_check(_panel().progress_bars.size()==3,"Three active fabrication lines")
			var torch: Node3D = hub.stage.bridge_scene._torch
			var start := torch.position
			await _frames(20)
			_check(start.distance_to(torch.position)>.04,"Articulated welder moves")
		if id in ["dorm","power"]:
			_check(not _panel().info_panel.visible,"Unobstructed first view")
			await _inspect()
			await _tap("Fold")
			_check(_panel().info_panel.visible,"Open management")
	await _tap("Deck_dorm")
	await _tap("Fold")
	var funds: int = meta.materials.lmd
	await _click_ui(Vector2(1076,413))
	_check(meta.room_level("dorm")==2 and meta.materials.lmd==funds-300,"Upgrade dormitory")
	meta.production_start = int(Time.get_unix_time_from_system())-630
	_panel().last_second = -1
	await _frames(3)
	var stock: int = meta.materials.combat_record
	await _click_ui(Vector2(1071,528))
	_check(meta.materials.combat_record==stock+4 and _panel().claim.disabled,"Collect precisely once")
	_key(KEY_F11)
	await _frames(3)
	_check(_panel().modal_id=="log" and meta.ship_log.size()>=2,"Live log")
	_key(KEY_ESCAPE)
	await _frames(3)
	_check(hub.page=="base" and _panel().modal_id=="","Esc dismisses log only")
	await _tap("Deck_home")
	_key(KEY_F10)
	await _frames(4)
	_check(_panel().modal_id=="menu","System menu")
	await _click_ui(Vector2(760,260))
	_check(hub.page=="crew" and hub.stage._actor!=null,"Crew remains in personnel")
	await _back()
	_key(KEY_F12)
	await _frames(4)
	_check(_panel().modal_id=="help","Help")
	await _click_ui(Vector2(847,182))
	for pair in [["Credits","store"],["Console","command"],["Deck_free","squad"]]:
		await _tap(pair[0])
		_check(hub.page==pair[1],pair[0])
		await _back()
	_key(KEY_F8)
	await _frames(7)
	_check(hub.page=="map","F8")
	await _click_ui(Vector2(1050,558))
	_check(hub.page=="squad","Stage to squad")
	await _click_ui(Vector2(1060,602))
	await _frames(9)
	_check(current_scene.name=="RTSWorld","Squad to battle")
	print("Bridge smoke: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
