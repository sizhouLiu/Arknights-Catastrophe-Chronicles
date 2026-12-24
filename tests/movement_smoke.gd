extends "res://tests/battle_smoke.gd"

# godot --headless --fixed-fps 60 --script tests/movement_smoke.gd
func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.enemy_ai_enabled = false  # Isolate the fixed training encounter.
	root.add_child(game)
	await _frames(5)
	var grid: RTSGridMap = game.grid_map
	var squad: Array[RTSCombatUnit] = game._all_player_units()
	var sniper := squad[3]
	var start := sniper.position
	var goal := grid.cell_to_world(Vector2i(14, 3))
	_click(start)
	_check(game.selected_units == [sniper], "Single selection")

	# Sample a single-click reference, then repeat the same mouse command at 10 Hz.
	_click(goal, true)
	var reference := PackedVector3Array()
	for tick in 300:
		await physics_frame
		reference.append(sniper.position)
	sniper.cancel_order()
	sniper.position = start
	var backwards := 0
	var deviation := 0.0
	for tick in reference.size():
		if tick % 6 == 0:
			_click(goal, true)
		var previous := sniper.position
		await physics_frame
		if sniper.position.x < previous.x - 0.0001:
			backwards += 1
		deviation = maxf(deviation, sniper.position.distance_to(reference[tick]))
	print("50 clicks: distance %.2f, backward frames %d, max deviation %.3f" % [sniper.position.distance_to(start), backwards, deviation])
	_check(backwards == 0, "No backward steps on a straight path")
	_check(deviation < 0.001, "Duplicate clicks match the single-click trajectory")
	_check(grid.world_to_cell(sniper.position) == Vector2i(14, 3), "Arrived under repeated input")

	# Force a route refresh mid-tile, then change the target and reverse deliberately.
	_click(start, true)
	await _frames(8)
	var before := sniper.position.x
	grid.set_walkable(Vector2i(22, 1), false)
	await _frames(1)
	_check(sniper.position.x < before, "A map revision does not pull the unit back to cell center")
	before = sniper.position.x
	_click(grid.cell_to_world(Vector2i(3,3)), true)
	await _frames(1)
	_check(sniper.position.x < before, "Nearby change of destination keeps forward momentum")
	_click(goal, true)
	await _frames(1)
	_check(sniper.velocity.x > 0.0, "A genuine reversal takes effect immediately")
	_key(KEY_S)
	var halted := sniper.position
	await _frames(8)
	_check(sniper.position == halted and sniper.order == Order.IDLE, "Stop still interrupts movement")
	grid.set_walkable(Vector2i(22, 1), true)

	var guard := squad[1]
	var around_wall := grid.cell_to_world(Vector2i(12, 6))
	var safe := true
	for tick in 300:
		guard.command_move(around_wall)
		await physics_frame
		safe = safe and grid.is_walkable(grid.world_to_cell(guard.position))
	_check(safe and grid.world_to_cell(guard.position) == Vector2i(12, 6), "Continuous orders navigate around a wall")

	var worker := squad[0]
	var ore: OreDeposit = game.deposits[0]
	for tick in 210:
		if tick % 6 == 0:
			worker.command_gather(ore)
		await physics_frame
	_check(game.resources > 100, "Repeated gather preserves approach and extraction progress")
	worker.cancel_order()

	_key(KEY_F)
	var group_goal := grid.cell_to_world(Vector2i(8, 3))
	for tick in 420:
		if tick % 3 == 0:
			var jitter := 0.3 if tick % 2 == 0 else -0.3
			_click(group_goal + Vector3(jitter, 0, -jitter), true)
		await physics_frame
	var slots := {}
	for unit in squad:
		var cell := grid.world_to_cell(unit.position)
		slots[cell] = true
		_check(cell == grid.world_to_cell(unit.destination) and not unit.is_moving(), "Formation member arrived")
	_check(slots.size() == squad.size(), "Rapid clicks preserve distinct formation slots")

	var enemy: RTSCombatUnit = game.enemy_units[0]
	# Include the first swing after navigating the occupied formation.
	for tick in 260 + ceili(guard.profile.windup * 60):
		guard.set_target(enemy)
		await physics_frame
		if not is_instance_valid(enemy) or enemy.health < enemy.max_health:
			break
	_check(not is_instance_valid(enemy) or enemy.health < enemy.max_health, "Focus spam allows pursuit and attacks")
	guard.command_move(start, true)
	await _frames(2)
	var engaged := guard.target
	guard.command_move(start, true)
	_check(is_instance_valid(engaged) and guard.target == engaged, "Repeat attack move preserves current engagement")
	guard.command_move(start)
	_check(guard.target == null and guard.order == Order.MOVE, "Plain move to same cell cancels combat")

	print("Movement smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
