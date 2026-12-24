extends "res://tests/battle_smoke.gd"

# godot --headless --fixed-fps 60 --script tests/force_attack_smoke.gd
func _attack(point: Vector3) -> void:
	_key(KEY_A)
	_click(point)

func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.enemy_ai_enabled = false  # Isolate the fixed training encounter.
	root.add_child(game)
	await _frames(5)
	var grid: RTSGridMap = game.grid_map
	var squad: Array[RTSCombatUnit] = game._all_player_units()
	var guard := squad[1]
	var sniper := squad[3]
	var caster := squad[4]
	var medic := squad[5]
	var hq: RTSFacility = game.headquarters
	_check(not sniper.set_target(guard), "Friendly targets require explicit attack")
	_click(sniper.global_position)
	_attack(sniper.global_position)
	_check(sniper.target == null, "Cannot attack self")
	_click(guard.global_position, true)
	_check(sniper.target == null and sniper.order == Order.MOVE, "Right-click ally is safe")
	_key(KEY_S)
	_attack(grid.cell_to_world(Vector2i(5,4)))
	await _frames(20)
	_check(sniper.target == null and guard.health == guard.max_health, "Attack move ignores friends")
	_key(KEY_S)
	_click(medic.global_position)
	_attack(guard.global_position)
	_check(medic.target == null, "Medic cannot damage a friendly")
	_click(sniper.global_position)
	_attack(guard.global_position)
	_check(sniper.target == guard, "A-click friendly focuses")
	await _frames(8)
	_check(guard.health < guard.max_health, "Friendly hit applies damage")
	_key(KEY_S)
	_check(sniper.target == null, "Stop cancels friendly fire")
	_key(KEY_F)
	_attack(guard.global_position)
	_check(guard.target == null and sniper.target == guard and caster.target == guard, "Group excludes target itself")
	await _frames(240)
	_check(not is_instance_valid(guard) and game.selected_units.size() == 6, "Friendly casualty removed from selection")
	_check(game.resources == 100 and game._living_enemy_count() == 4, "No kill reward or enemy count changes")
	_check(sniper.target == null and sniper.order == Order.IDLE, "Does not acquire another friendly")
	_key(KEY_B)
	_key(KEY_D)
	_key(KEY_1)
	var cell := Vector2i(2,14)
	_click(grid.cell_to_world(cell))
	var barracks: RTSFacility = game.active_site
	_check(barracks != hq and grid.is_occupied(cell), "Barracks deployed")
	_key(KEY_F)
	_attack(barracks.global_position)
	_check(sniper.target == barracks, "Forced attack on deployed facility")
	for i in 360:
		if barracks.health < barracks.max_health:
			break
		await physics_frame
	_check(barracks.health < barracks.max_health, "Facility takes damage")
	_click(barracks.global_position)
	_key(KEY_7)
	_check(barracks.jobs.size() == 1, "Facility is selected with pending production")
	await _frames(380)
	_check(not is_instance_valid(barracks) and not grid.is_occupied(cell), "Destroyed site frees footprint")
	_check(game.active_site == null and game.facilities.size() == 1 and game.placed_buildings == 1, "Destroyed site drops selection and count")
	_check(game.resources == 57 and game._all_player_units().size() == 6, "No rewards or units from destroyed queue")
	var melee := squad[2]
	_click(melee.global_position)
	_attack(hq.position)
	var before := hq.health
	await _frames(250)
	_check(hq.health < before, "Melee reaches side of large HQ")
	_check(not hq.footprint().has_point(grid.world_to_cell(melee.position)), "Melee stays outside occupied cells")
	_key(KEY_F)
	_attack(hq.position)
	await _frames(50)
	_key(KEY_S)
	_check(hq.health < hq.max_health and hq.is_alive(), "Command base can be damaged")
	var hp := hq.health
	_key(KEY_B)
	_key(KEY_D)
	_check(hq.mobile and hq.health == hp, "Packing preserves damage")
	_key(KEY_F)
	_attack(hq.position)
	_check(caster.target == hq, "Mobile HQ can be targeted")
	await _frames(750)
	_check(not is_instance_valid(hq) and game.headquarters == null, "HQ destroyed cleanly")
	_key(KEY_B)
	_check(not game.active_site and game.hud._buttons[&"build"].disabled, "HQ shortcuts safe after loss")
	_attack(game.enemy_units[0].position)
	_check(sniper.target == game.enemy_units[0], "Enemy focus still works")
	print("Force attack smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
