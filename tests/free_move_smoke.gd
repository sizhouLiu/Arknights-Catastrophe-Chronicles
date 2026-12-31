extends "res://tests/map_smoke.gd"

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = current_scene
	await _frames(5)
	var grid: RTSGridMap = game.grid_map
	_check(grid.grid_size == Vector2i(96,72) and game.deposits.size() == 22, "Large battlefield with 22 deposits")
	_check(game.level.validation_error().is_empty(), "All resources and starts are connected")
	var unit: RTSCombatUnit = game.selected_units[1]
	var one: Array[RTSCombatUnit] = [unit]
	game._set_selected_units(one)
	var cell := Vector2i(18,40)
	var first := grid.cell_to_world(cell)+Vector3(-0.61,0,0.42)
	var second := grid.cell_to_world(cell)+Vector3(0.39,0,-0.59)
	_click(first,true)
	_check(unit._path.size() == 1 and unit.flat_distance(first)>2, "Unobstructed movement is a single straight line")
	await _frames(90)
	_check(unit.flat_distance(first)<0.01 and not unit.is_moving(),"Click keeps fractional coordinates")
	_click(second,true)
	await _frames(30)
	_check(unit.flat_distance(second)<0.01,"Second click moves inside the same tile")
	_click(first,true)
	await _frames(5)
	_click(second,true)
	grid.set_walkable(Vector2i(1,1),false)
	await _frames(30)
	_check(unit.flat_distance(second)<0.01,"In-flight retarget and terrain revision keep the exact goal")
	var near_wall := grid.cell_to_world(Vector2i(15,47))+Vector3(0,0,0.95)
	var safe := grid.standing_point(near_wall,unit.radius())
	_check(is_equal_approx(near_wall.z-safe.z,unit.radius()-0.05),"Wall clearance respects unit radius")
	var overview: RTSBattleMap
	for control in game.get_node("Interface").get_children():
		if control is RTSBattleMap:
			overview = control
	var focus: Vector3 = game._focus
	var goal := grid.cell_to_world(Vector2i(45,35))+Vector3(0.3,0,0.22)
	var click := overview.global_position+overview._pos(goal)
	_key(KEY_F)
	_drag(click,click,MOUSE_BUTTON_RIGHT)
	var squad: Array[RTSCombatUnit] = game.selected_units
	_check(squad.all(func(u): return u.order == Order.MOVE and u.destination.distance_to(goal)<1.8), "Minimap sends compact squad")
	_key(KEY_A)
	_drag(click,click)
	_check(game._focus == focus and squad.all(func(u): return u.order == Order.ADVANCE), "Minimap attack-move keeps camera still")
	var elapsed := 0
	while elapsed < 1800 and squad.any(func(u): return u.is_moving()):
		await physics_frame
		elapsed += 1
	print("Spawn to central ore field: %.2f s" % (elapsed/60.0))
	await _frames(40)
	_check(squad.all(func(u): return u.flat_distance(u.destination)<0.01 and not u.is_moving()), "All seven traverse a ramp and regroup")
	var offsets := PackedVector3Array()
	for member in squad:
		offsets.append(member.position)
	var nudge := Vector3(-0.37,0,0.21)
	game._issue_move(goal+nudge)
	await _frames(45)
	for i in squad.size():
		_check(squad[i].flat_distance(offsets[i]+nudge)<0.01,"Short move preserves offsets")
	var pair: Array[RTSCombatUnit] = [squad[3],squad[4]]
	game._set_selected_units(pair)
	var shared := Vector2i(41,35)
	game._issue_move(grid.cell_to_world(shared))
	await _frames(220)
	_check(pair.all(func(u): return grid.world_to_cell(u.position) == shared and not u.is_moving()), "Two operators can share one terrain cell")
	_check(pair[0].flat_distance(pair[1].position) >= pair[0].radius()+pair[1].radius(), "Shared tile still respects collision radii")
	var doc := RTSLevel.blank(Vector2i(48,36))
	for y in doc.size.y:
		if y != 17:
			doc.walls[Vector2i(18,y)] = true
	var narrow = load("res://scenes/main.tscn").instantiate()
	narrow.level = doc
	change_scene_to_node(narrow)
	await scene_changed
	game = current_scene
	await _frames(4)
	grid = game.grid_map
	goal = grid.cell_to_world(Vector2i(26,17))+Vector3(0.8,0,0.2)
	game._issue_move(goal)
	var safe_route := true
	for tick in 1050:
		await physics_frame
		for member in game.selected_units:
			safe_route = safe_route and grid.is_walkable(grid.world_to_cell(member.position))
	_check(safe_route,"No unit cut through the wall")
	_check(game.selected_units.all(func(u): return u.flat_distance(u.destination)<0.01 and u.flat_distance(goal)<1.8 and not u.is_moving()),"Seven operators pass a one-tile choke and settle")
	print("Free movement smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
