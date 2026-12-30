extends "res://tests/battle_smoke.gd"

func _mouse(pos: Vector2, down: bool, button := MOUSE_BUTTON_LEFT, shift := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.shift_pressed = shift
	event.position = pos
	event.global_position = pos
	event.pressed = down
	root.push_input(event,true)

func _drag(start: Vector2, end: Vector2, button := MOUSE_BUTTON_LEFT, shift := false) -> void:
	_mouse(start,true,button,shift)
	var motion := InputEventMouseMotion.new()
	motion.position = end
	motion.relative = end - start
	motion.button_mask = 1 << (button-1)
	root.push_input(motion,true)
	_mouse(end,false,button)

func _cell(board: RTSLevelCanvas, x: int, y: int) -> Vector2:
	return board.global_position + board.screen_cell(Vector2i(x,y))

func _run() -> void:
	for dimensions in [Vector2i(24,18),Vector2i(32,24),Vector2i(48,36),Vector2i(64,48),Vector2i(80,60),Vector2i(96,72)]:
		var doc := RTSLevel.blank(dimensions)
		_check(doc.validation_error().is_empty() and RTSLevel.decode(doc.encode()).size == dimensions, "Valid preset " + str(dimensions))
	var bad := RTSLevel.blank(Vector2i(32,24))
	var raw := bad.encode()
	raw.starts.guard = raw.starts.hq
	_check(not RTSLevel.decode(raw), "Reject overlapping starts")
	raw = bad.encode()
	raw.mines.append([32,10,30])
	_check(not RTSLevel.decode(raw), "Reject out of bounds")
	raw.walls = ["bad data"]
	_check(not RTSLevel.decode(raw), "Malformed data rejected")
	for y in bad.size.y:
		bad.walls[Vector2i(15,y)] = true
	_check(not bad.validation_error().is_empty(), "No path across sealed map")
	bad.walls.erase(Vector2i(15,10))
	_check(bad.validation_error().is_empty(), "One open passage restores connectivity")
	var original = load("res://scenes/main.tscn").instantiate()
	original.level_path = "res://data/maps/灰脊矿区.json"
	change_scene_to_node(original)
	await scene_changed
	game = current_scene
	await _frames(8)
	_check(game.grid_map.grid_size == Vector2i(48,36) and game.deposits.size() == 10, "Ridge layout and deposits")
	var initial: Vector3 = game.camera.position
	var minimap: RTSBattleMap
	for child in game.get_node("Interface").get_children():
		if child is RTSBattleMap:
			minimap = child
			break
	_drag(minimap.position + Vector2(40,40), minimap.position + Vector2(140,77))
	_check(game.camera.position.x > initial.x, "Minimap pan")
	_drag(Vector2(640,320),Vector2(640,320),MOUSE_BUTTON_WHEEL_UP)
	_check(game._zoom < 1, "Battle zoom")
	var prev: Vector3 = game.camera.position
	_drag(Vector2(640,320),Vector2(700,320),MOUSE_BUTTON_MIDDLE)
	_check(game.camera.position != prev, "Middle drag")
	_key(KEY_SPACE)
	_check(game.camera.position.x < 0, "Jump to selection")
	_drag(Vector2(105,108),Vector2(105,108))
	await _frames(5)
	_check(game.editor and game.editor.visible,"Mouse opens editor")
	var editor = game.editor
	var board: RTSLevelCanvas = editor.board
	var timer: float = game.commander.next_attack
	await _frames(20)
	_check(game.commander.next_attack == timer,"Editor suspends match")
	_key(KEY_2)
	_drag(_cell(board,4,3),_cell(board,10,3))
	_check(board.layout.walls.has(Vector2i(4,3)) and board.layout.walls.has(Vector2i(7,3)) and board.layout.walls.has(Vector2i(10,3)), "Continuous painting between mouse samples")
	_check(not game.level.walls.has(Vector2i(4,3)), "Editing does not mutate running level")
	_drag(_cell(board,7,3),_cell(board,7,3),MOUSE_BUTTON_RIGHT)
	_check(not board.layout.walls.has(Vector2i(7,3)), "Right eraser")
	editor._restore(true)
	_check(board.layout.walls.has(Vector2i(7,3)), "Undo one stroke")
	editor._restore(false)
	_check(not board.layout.walls.has(Vector2i(7,3)), "Redo")
	_drag(_cell(board,15,3),_cell(board,11,1),MOUSE_BUTTON_LEFT,true)
	_check(board.layout.walls.has(Vector2i(15,1)) and board.layout.walls.has(Vector2i(11,3)), "Reverse rectangle fill")
	_drag(_cell(board,11,1),_cell(board,15,3),MOUSE_BUTTON_RIGHT,true)
	_check(not board.layout.walls.has(Vector2i(15,1)), "Rectangle eraser")
	_key(KEY_3)
	board.amount = 350
	_drag(_cell(board,7,3),_cell(board,7,3))
	_check(board.layout.mines.get(Vector2i(7,3)) == 350,"Paint custom ore")
	_key(KEY_1)
	_drag(_cell(board,4,18),_cell(board,6,18))
	_check(board.layout.points[0] == Vector2i(4,18), "Reject HQ overlapping a unit")
	_drag(_cell(board,4,18),_cell(board,3,19))
	_check(board.layout.points[0] == Vector2i(3,19), "Drag HQ")
	_drag(_cell(board,44,16),_cell(board,44,11))
	_check(board.layout.points[8] == Vector2i(43,10), "Preserve grab offset for building")
	var tmp := OS.get_cache_dir().path_join("acc-map-test-" + str(Time.get_ticks_usec()))
	editor.folder = tmp
	editor.filename.text = "测试地图"
	editor._save()
	var path := tmp.path_join("测试地图.json")
	var loaded := RTSLevel.read(path)
	_check(loaded and loaded.encode() == board.layout.encode(),"Saved JSON round trip")
	_check(board.layout.save(tmp,"../test") != OK,"Invalid filename rejected")
	editor.dimensions.select(3)
	editor._new_level()
	_check(board.layout.size == Vector2i(64,48), "New layout size")
	editor._open()
	_check(board.layout.encode() == loaded.encode(), "Reopen saved layout through dropdown")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(tmp)
	_key(KEY_F2)
	await _frames(8)
	_check(not editor.visible and game.commander.next_attack < timer, "Resume existing match")
	_key(KEY_F2)
	await _frames(4)
	_key(KEY_F6)
	await _frames(10)
	game = current_scene
	_check(not editor.visible and game.editor == editor, "Playtest preserves editor")
	_check(game.grid_map.world_to_cell(game.headquarters.position) == loaded.points[0], "Edited headquarters in game")
	_check(game.commander.scout_route[0] == loaded.points[0] and game.facilities[0].anchor == loaded.points[8], "Edited patrol and factory")
	_check(not game.grid_map.is_walkable(Vector2i(5,3)), "Edited terrain in A* grid")
	_check(game.deposits.any(func(ore): return ore.remaining == 350), "Edited ore in game")
	_key(KEY_F2)
	await _frames(4)
	_check(editor.visible and board.layout.encode() == loaded.encode(),"Back to intact document")
	editor.dimensions.select(3)
	editor._new_level()
	_key(KEY_F6)
	await _frames(10)
	game = current_scene
	_check(game.grid_map.grid_size == Vector2i(64,48) and game.grid_map.map_origin == Vector3(-64,0,-48), "Playtest a larger document")
	game.match_finished = true
	_key(KEY_R)
	await _frames(8)
	game = current_scene
	_check(not game.match_finished and game.level.size == Vector2i(64,48), "Restart preserves edited map")
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = current_scene
	_key(KEY_B)
	_key(KEY_D)
	_check(not game.headquarters.mobile, "Deploy at the city start before the first wave")
	await _frames(6600)
	_check(game.commander.wave >= 2 and not game.headquarters, "AI crosses the city and assaults an occupied start")
	change_scene_to_file("res://scenes/map_editor.tscn")
	await scene_changed
	game = current_scene
	await _frames(5)
	_check(game.editor.visible and not game.can_process(), "Standalone editor scene")
	print("Map smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
