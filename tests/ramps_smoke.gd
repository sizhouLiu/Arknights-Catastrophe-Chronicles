extends "res://tests/map_smoke.gd"

func _run() -> void:
	var doc := RTSLevel.blank(Vector2i(48,36))
	var hill := Vector2i(17,12)
	var entrance := hill + Vector2i(0,3)
	var foot := entrance + Vector2i.LEFT
	var low := hill + Vector2i.LEFT
	for x in range(17,22):
		for y in range(12,17):
			doc.highlands[Vector2i(x,y)] = true
	_check(doc.validation_error().is_empty(),"Impassable scenic plateau allowed")
	var mine := hill + Vector2i.RIGHT
	doc.mines[mine] = 100
	_check(not doc.validation_error().is_empty(),"Unreachable mine rejected")
	_check(not doc.set_ramp(foot,foot+Vector2i.UP,true),"No ramp between same-level cells")
	_check(not doc.set_ramp(foot,entrance+Vector2i.UP,true),"No diagonal ramp")
	_check(not doc.set_ramp(mine,mine+Vector2i.UP,true),"No ramp under ore")
	_check(doc.set_ramp(foot,entrance,true) and doc.validation_error().is_empty(),"One explicit entrance connects mine")
	var restored := RTSLevel.decode(doc.encode())
	_check(restored.ramps == doc.ramps,"Edge serialization")
	var bad := doc.encode()
	bad.ramps.append([50,8,51,8])
	_check(not RTSLevel.decode(bad),"Reject invalid edge")
	var grid := RTSGridMap.new()
	root.add_child(grid)
	grid.configure(doc.size,doc.highlands)
	_check(grid.find_path(grid.cell_to_world(low),grid.cell_to_world(hill)).is_empty(),"No automatic ramp")
	_check(grid.find_path(grid.cell_to_world(hill),grid.cell_to_world(low)).is_empty(),"Cannot jump down a cliff")
	_check(not grid.can_step(low,hill+Vector2i.DOWN),"No diagonal shortcut")
	grid.configure(doc.size,doc.highlands,doc.ramps)
	var start := grid.cell_to_world(low)
	var goal := grid.cell_to_world(hill)
	var ramp := grid.cell_to_world(entrance)
	var path := grid.find_path(start,goal)
	_check(path.has(ramp) and path.has(grid.cell_to_world(foot)), "Path detours via designed edge")
	_check(grid.find_path(goal,start).has(ramp),"Ramp works downhill")
	_check(grid.detour(start,hill,[entrance]).is_empty(), "Temporary avoidance cannot bypass cliff")
	_check(grid.set_occupied(Vector2i.ONE,entrance,true) and grid.find_path(start,goal).is_empty(),"Blocking the only entrance invalidates routes")
	grid.set_occupied(Vector2i.ONE,entrance,false)
	_check(not grid.find_path(start,goal).is_empty(),"Opening entrance restores routes")
	var walker := RTSUnitAgent.new()
	walker.grid_map = grid
	walker.position = start
	root.add_child(walker)
	walker.move_to(goal)
	var previous := low
	var crossings := 0
	for i in 240:
		await physics_frame
		var cell := grid.world_to_cell(walker.position)
		if grid.high(cell) != grid.high(previous):
			crossings += 1
			_check(previous == foot and cell == entrance,"Vehicle crosses only at ramp")
		previous = cell
	_check(crossings == 1 and previous == hill, "Vehicle arrives")
	walker.free()
	grid.free()

	game = load("res://scenes/main.tscn").instantiate()
	game.level = doc
	root.add_child(game)
	await _frames(5)
	grid = game.grid_map
	var worker: RTSCombatUnit = game.selected_units[0]
	worker.position = grid.cell_to_world(low,0.65)
	var ore: OreDeposit = game.deposits.back()
	_check(worker.command_gather(ore),"Miner accepts plateau order")
	var crossed := false
	for i in 320:
		await physics_frame
		if grid.world_to_cell(worker.position) == entrance:
			crossed = true
	_check(crossed and game.resources > 100,"Miner traverses ramp before gathering")
	var drone: RTSCombatUnit = game._spawn(load("res://data/operators/drone.tres"),low,&"player")
	drone.command_move(goal)
	await _frames(30)
	_check(grid.world_to_cell(drone.position) == hill,"Drone crosses sheer wall")
	_key(KEY_F2)
	await _frames(4)
	var board: RTSLevelCanvas = game.editor.board
	var at := (_cell(board,foot.x,foot.y)+_cell(board,entrance.x,entrance.y))*0.5
	_key(KEY_8)
	_drag(at,at)
	_check(board.layout.ramps.is_empty() and not board.layout.validation_error().is_empty(),"Cliff tool seals ramp")
	game.editor._restore(true)
	_check(board.layout.ramps.size() == 1,"Undo slope edit")
	_key(KEY_7)
	_drag(at,at,MOUSE_BUTTON_RIGHT)
	_check(board.layout.ramps.is_empty(),"Right-click closes ramp")
	board.brush = 3
	_drag(at,at)
	_check(board.layout.ramps.size() == 3,"Wide brush opens parallel ramps")
	_key(KEY_6)
	board.brush = 1
	_drag(_cell(board,entrance.x,entrance.y),_cell(board,entrance.x,entrance.y))
	_check(board.layout.ramps.size() == 2 and not board.layout.ramps.has(foot+entrance),"Changing heights removes stale ramp only")
	print("Ramps smoke: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
