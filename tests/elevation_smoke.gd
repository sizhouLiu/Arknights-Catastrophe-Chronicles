extends "res://tests/map_smoke.gd"

func _run() -> void:
	var original = load("res://scenes/main.tscn").instantiate()
	original.level_path = "res://data/maps/灰脊矿区.json"
	change_scene_to_node(original)
	await scene_changed
	game = current_scene
	await _frames(8)
	var screen := Vector2(1280,720)
	for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var mouse: Vector2 = screen*0.5 + direction*(screen*0.5-Vector2.ONE)
		var edge: Vector2 = game._edge_vector(mouse,screen)
		_check(edge.normalized() == direction and edge.length() > 0.9, "Camera edge " + str(direction))
	_check(game._edge_vector(screen*0.5,screen) == Vector2.ZERO, "No center drift")
	_check(game._edge_vector(Vector2(-1,20),screen) == Vector2.ZERO, "Mouse outside")
	_check(is_equal_approx(game._edge_vector(Vector2(1,1),screen).length(),1.0), "Diagonal speed cap")
	_check(game._edge_vector(Vector2(12,300),screen).length() < game._edge_vector(Vector2(2,300),screen).length(), "Progressive edge speed")
	_key(KEY_F2)
	await _frames(4)
	var editor = game.editor
	var board: RTSLevelCanvas = editor.board
	_key(KEY_5)
	_drag(_cell(board,7,11),_cell(board,8,12),MOUSE_BUTTON_LEFT,true)
	_check(board.layout.highlands.has(Vector2i(8,12)) and board.layout.mines.has(Vector2i(8,12)), "Raise mineral deposit without replacing it")
	_check(not board.layout.validation_error().is_empty(), "Sealed high ore has no reachable mining position")
	_key(KEY_7)
	var entrance := (_cell(board,6,11)+_cell(board,7,11))*0.5
	_drag(entrance,entrance)
	_check(board.layout.validation_error().is_empty(), "Hand-painted ramp opens access to high ore")
	_key(KEY_5)
	_drag(_cell(board,4,18),_cell(board,4,18))
	_check(board.layout.highlands.has(Vector2i(3,17)) and board.layout.highlands.has(Vector2i(5,19)), "Lift entire foundation")
	_key(KEY_6)
	_drag(_cell(board,4,18),_cell(board,4,18))
	_check(not board.layout.highlands.has(Vector2i(5,19)), "Lower foundation")
	editor._restore(true)
	_check(board.layout.highlands.has(Vector2i(5,19)), "Undo elevation stroke")
	editor._restore(false)
	var classic := RTSLevel.read("res://data/maps/前哨演练.json")
	_check(classic != null and classic.highlands.is_empty(),"Legacy flat map")
	var raw := board.layout.encode()
	var doc := RTSLevel.decode(raw)
	_check(doc != null and doc.highlands == board.layout.highlands, "Height data round trip")
	raw.highlands.append([4,18])
	_check(not RTSLevel.decode(raw), "Reject partial foundation")
	_key(KEY_F6)
	await _frames(8)
	game = current_scene
	var grid: RTSGridMap = game.grid_map
	var vision := grid.vision
	var ridge := Vector2i(13,16)
	var notch := Vector2i(10,16)
	var upper := grid.cell_to_world(ridge)
	var lower := grid.cell_to_world(notch)
	_check(grid.high(ridge) and is_equal_approx(upper.y,RTSTerrain.RISE) and lower.y == 0,"High and low surfaces")
	_check(not grid.can_place(Vector2i(2,2),notch) and grid.can_place(Vector2i(2,2),ridge),"Flat building footprint required")
	_check(is_equal_approx(game.deposits[0].position.y,RTSTerrain.RISE+1.2), "Raised ore placement")
	var midpoint := lower + Vector3.RIGHT * grid.cell_size * 0.5
	midpoint.y = grid.elevation(midpoint)
	_check(midpoint.y > 0 and midpoint.y < RTSTerrain.RISE, "Interpolated ramp")
	for location in [upper,lower,midpoint]:
		var screen_point: Vector2 = game.camera.unproject_position(location)
		var hit: Vector3 = game._screen_to_ground(screen_point)
		_check(hit.distance_to(location)<0.002,"Raycast matches terrain " + str(location))
	var scout: RTSCombatUnit = game.selected_units[0]
	var sniper: RTSCombatUnit = game.selected_units[3]
	var hostile: RTSCombatUnit = game._spawn(sniper.profile,ridge,&"enemy")
	# Freeze the high sniper during the detection and movement tests.
	hostile.set_physics_process(false)
	sniper.position = lower + Vector3.UP*0.65
	vision.refresh(game.get_children())
	_check(not hostile.visible and not hostile.visible_to(&"player"),"Ground-level player cannot see uphill")
	_check(sniper.visible_to(&"enemy") and hostile.set_target(sniper), "High enemy sees and focuses downhill")
	_check(not sniper.set_target(hostile) and sniper._acquire_enemy() == null,"No blind focus or automatic acquisition")
	_check(not game._attack_target_at(game.camera.unproject_position(hostile.position)), "Hidden enemy model not selectable")
	var pixel := ridge * RTSVision.SCALE + Vector2i.ONE
	_check(vision._mask.get_pixelv(pixel).a > 0.7, "Unexplored plateau stays dark inside low sight circle")
	var hp := sniper.health
	hostile.set_physics_process(true)
	await _frames(35)
	_check(sniper.health < hp and hostile.health == hostile.max_health,"High sniper fires without being revealed")
	hostile.cancel_order()
	hostile.set_physics_process(false)
	var goal := grid.cell_to_world(Vector2i(12,15))
	scout.command_move(goal)
	var on_slope := false
	for i in 100:
		await physics_frame
		if scout.position.y > 0.68 and scout.position.y < RTSTerrain.RISE + 0.62:
			on_slope = true
	_check(on_slope and absf(scout.position.y-0.65-RTSTerrain.RISE)<0.001, "Walking up slope")
	_check(hostile.visible and hostile.visible_to(&"player") and sniper.set_target(hostile), "High allied observer grants shared sight")
	_check(vision._mask.get_pixelv(pixel).a == 0,"Plateau revealed")
	scout.command_move(grid.cell_to_world(Vector2i(9,15)))
	await _frames(100)
	_check(absf(scout.position.y-0.65)<0.001 and not hostile.visible and not sniper.target,"Descent breaks focus")
	var alpha := vision._mask.get_pixelv(pixel).a
	_check(alpha > 0.45 and alpha < 0.6,"Remembered plateau remains fogged")
	hostile.position = grid.cell_to_world(notch,0.65)
	sniper.position = grid.cell_to_world(ridge,0.65)
	vision.refresh(game.get_children())
	_check(not sniper.visible_to(&"enemy") and hostile.visible, "Symmetric height rule after swapping positions")
	var drone: RTSCombatUnit = game._spawn(load("res://data/operators/drone.tres"),notch,&"enemy")
	vision.refresh(game.get_children())
	_check(sniper.visible_to(&"enemy"),"Air reconnaissance")
	drone.command_move(upper)
	await _frames(70)
	_check(absf(drone.position.y-3.65) < 0.001,"Aircraft altitude independent of terrain")
	print("Elevation smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
