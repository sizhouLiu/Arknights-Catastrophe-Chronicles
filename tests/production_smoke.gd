extends "res://tests/battle_smoke.gd"

# godot --headless --fixed-fps 60 --script tests/production_smoke.gd
func _button(index: int) -> void:
	await _frames(3)
	var button: Button = game.hud._actions.get_child(index)
	var event := InputEventMouseButton.new()
	event.position = button.get_global_rect().get_center()
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_LEFT
	for down in [true, false]:
		event.pressed = down
		root.push_input(event, true)

func _unit(title: String) -> RTSCombatUnit:
	for unit in game._all_player_units():
		if unit.profile.title == title:
			return unit
	return null

func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.enemy_ai_enabled = false  # Isolate the fixed training encounter.
	root.add_child(game)
	await _frames(6)
	var grid: RTSGridMap = game.grid_map
	var hq: RTSFacility = game.headquarters
	_click(hq.position)
	_check(game.active_site == hq and hq.mobile, "Select mobile HQ")
	_click(grid.cell_to_world(Vector2i(0, 10)), true)
	_key(KEY_D)
	_check(hq.mobile, "Cannot deploy while driving")
	await _frames(100)
	_key(KEY_D)
	_check(hq.mobile and grid.world_to_cell(hq.position) == Vector2i(0,10), "Cannot deploy over edge")
	_click(grid.cell_to_world(Vector2i(2,11)), true)
	await _frames(100)
	await _button(0)
	_check(not hq.mobile and grid.is_occupied(Vector2i(1,10)), "Deploy via HUD")
	_key(KEY_D)
	_check(hq.mobile and not grid.is_occupied(Vector2i(1,10)), "Packing frees footprint")
	_key(KEY_D)
	_key(KEY_2)
	_click(hq.position)
	_check(game.placed_buildings == 1 and game.resources == 100, "Reject overlap without charge")
	_click(grid.cell_to_world(Vector2i(8,6)))
	_check(game.placed_buildings == 1, "Reject terrain")
	_click(grid.cell_to_world(Vector2i(8,12)), true)
	_check(game.plan == null and not game.building_preview.visible, "Cancel placement")
	await _button(0)
	_click(grid.cell_to_world(Vector2i(1,14)))
	var barracks: RTSFacility = game.active_site
	_check(barracks.definition.products.size() == 7 and game.resources == 75, "Barracks constructed")
	await _button(1)
	_check(barracks.jobs.size() == 1 and game.resources == 63, "Queue a guard with mouse")
	_key(KEY_3)
	await _button(7)
	_check(barracks.jobs.size() == 1 and game.resources == 63 and barracks.elapsed > 0.0, "Refund last without losing progress")
	_key(KEY_B)
	_key(KEY_2)
	_click(grid.cell_to_world(Vector2i(8,12)))
	var factory: RTSFacility = game.active_site
	_check(game.resources == 28 and grid.is_occupied(Vector2i(10,13)), "Heavy factory 3 by 2")
	_key(KEY_2)
	_check(factory.jobs.is_empty() and game.resources == 28, "Cannot overspend")
	_key(KEY_1)
	var rally := grid.cell_to_world(Vector2i(9,16))+Vector3(0.43,0,-0.22)
	_click(rally, true)
	_check(factory.rally == Vector2i(9,16), "Rally")
	await _frames(400)
	_check(game._all_player_units().size() == 9 and factory.jobs.is_empty() and barracks.jobs.is_empty(), "Independent production")
	var car := _unit("突击车")
	_check(car != null and car.flat_distance(rally)<0.01, "Exact rally reached")
	_key(KEY_F)
	_click(game.deposits[0].global_position, true)
	await _frames(880)
	_check(game.resources == 66, "Harvest funds next tank")
	_click(factory.position)
	_key(KEY_2)
	_check(game.resources == 26 and factory.jobs.size() == 1, "Tank purchased")
	_key(KEY_B)
	_key(KEY_3)
	_click(grid.cell_to_world(Vector2i(8,3)))
	var pad: RTSFacility = game.active_site
	_check(game.resources == 1 and game.placed_buildings == 4, "Assembly station constructed")
	_key(KEY_F)
	_click(game.deposits[0].global_position, true)
	await _frames(500)
	_check(_unit("主战坦克") != null, "Tank deployed")
	_click(pad.position)
	_key(KEY_1)
	_check(pad.jobs.size() == 1, "Drone purchased")
	var ring := pad.footprint().grow(1)
	for x in range(ring.position.x, ring.end.x):
		for y in range(ring.position.y, ring.end.y):
			if not pad.footprint().has_point(Vector2i(x,y)):
				grid.set_walkable(Vector2i(x,y), false)
	await _frames(260)
	_check(pad.progress() == 1 and not _unit("无人机"), "Blocked exit holds completion")
	grid.set_walkable(Vector2i(9,5), true)
	await _frames(3)
	var drone := _unit("无人机")
	_check(drone and drone.airborne and pad.jobs.is_empty(), "Opening exit releases drone once")
	_click(drone.global_position)
	_key(KEY_M)
	_click(grid.cell_to_world(Vector2i(9,10)))
	await _frames(95)
	_check(grid.world_to_cell(drone.position) == Vector2i(9,10), "Flight crosses obstacles")
	_key(KEY_F)
	_check(game.selected_units.size() == 11, "All produced units controllable")
	_click(game.deposits.back().global_position, true)
	await _frames(700)
	_click(barracks.position)
	for i in 6:
		_key(KEY_1)
	_check(barracks.jobs.size() == 5, "Queue limited to five")
	var before: int = game.resources
	for i in 5:
		game._facility_action(&"refund", 0)
	_check(barracks.jobs.is_empty() and game.resources == before + 50, "Cancellation refunds all five jobs")
	_key(KEY_F)
	_key(KEY_A)
	_click(grid.cell_to_world(Vector2i(21, 11)))
	_check(drone.order == RTSCombatUnit.Order.ADVANCE and car.order == RTSCombatUnit.Order.ADVANCE and _unit("主战坦克").order == RTSCombatUnit.Order.ADVANCE, "Vehicles accept attack move")
	await _frames(1400)
	_check(game._living_enemy_count() == 0, "Combined arms clear battle")
	print("Production smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
