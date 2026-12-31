extends "res://tests/battle_smoke.gd"

# godot --headless --fixed-fps 60 --script tests/enemy_ai_smoke.gd
func _start_match() -> void:
	if is_instance_valid(game):
		game.queue_free()
		await process_frame
	game = load("res://scenes/main.tscn").instantiate()
	# Keep timing and coordinates of the original compact encounter.
	game.level_path = "res://data/maps/前哨演练.json"
	root.add_child(game)
	await _frames(4)

func _find_enemy(title: String) -> RTSCombatUnit:
	for unit in game.enemy_units:
		if unit.profile.title == title:
			return unit
	return null

func _enemy_site(id: StringName) -> RTSFacility:
	for site in game.facilities:
		if site.faction == &"enemy" and site.definition.building_id == id:
			return site
	return null

func _run() -> void:
	await _start_match()
	var ai: EnemyCommander = game.commander
	var worker := _find_enemy("先锋")
	var barracks := _enemy_site(&"barracks")
	var factory := _enemy_site(&"factory")
	_check(game.enemy_sites == 2 and game.placed_buildings == 0, "Separate building ownership")
	_check(worker.order == Order.GATHER, "Worker automatically seeks ore")
	var first_mine := worker.deposit
	_click(barracks.position)
	_check(not game.active_site, "Cannot operate enemy barracks")
	_click(factory.position, true)
	_check(not factory.visible and not game.selected_units[0].target, "Cannot focus hidden factories")
	var scout: RTSCombatUnit = game.selected_units[0]
	var start := scout.position
	scout.position = game.grid_map.cell_to_world(Vector2i(16,12))
	game.grid_map.vision.refresh(game.get_children())
	_click(factory.position, true)
	_check(factory.visible and scout.target == factory, "Right click focuses a revealed building")
	_check(game.selected_units[1].target == factory, "Scout vision is shared with the entire team")
	scout.position = start
	game.grid_map.vision.refresh(game.get_children())
	await _frames(2)
	_check(not factory.visible and not scout.target and not game.selected_units[1].target, "Fog breaks existing focus orders")
	_check(not worker.visible_to(&"player") and not scout.visible_to(&"enemy"), "Both teams lose sight outside coverage")
	_check(not game._attack_target_at(game.camera.unproject_position(worker.position)), "Cannot A-click hidden models")
	_check(not RTSFacility.can_build(game.grid_map, Vector2i(17,14), game.PLANS[0]), "Cannot build in fog")
	_key(KEY_S)
	await _frames(140)
	_check(game.resources == 100 and first_mine.remaining < 60, "Enemy ore doesn't credit player")
	_check(ai.resources == 10 + 60 - first_mine.remaining, "Mining creates only the extracted amount")
	await _frames(140)
	_check(barracks.jobs.size() == 1 and barracks.elapsed > 0, "Training takes time in a real queue")
	_check(ai.resources == 70 - first_mine.remaining - barracks.jobs[0].cost, "Paid exact unit price")
	await _frames(570)
	_check(_find_enemy("狙击") != null and _find_enemy("近卫") != null, "Barracks produces fighters")
	_check(not is_instance_valid(first_mine) and is_instance_valid(worker.deposit), "Moves to another deposit")
	_check(ai.wave == 0, "No early rush")
	await _frames(380)
	_check(ai.wave == 1 and _find_enemy("突击车") != null, "Wave launch and factory vehicle")
	var hurt := false
	for i in 900:
		await physics_frame
		for unit in game.selected_units:
			if unit.health < unit.max_health:
				hurt = true
	_check(hurt, "Attacks players without user orders")
	_check(_find_enemy("主战坦克") != null, "Produces tank")
	await _frames(1300)
	_check(ai.wave >= 2 and (not game.headquarters or game.headquarters.health < game.headquarters.max_health), "Second wave threatens HQ")
	await _frames(1500)
	_check(game.match_finished and game.hud._wave.text == "作战失败", "Defeat state")

	await _start_match()
	worker = _find_enemy("先锋")
	worker.take_damage(9999)
	await _frames(40)
	_check(_enemy_site(&"barracks").jobs[0] == EnemyCommander.WORKER and game.commander.resources == 0, "Pays to replace worker")
	await _frames(200)
	_check(_find_enemy("先锋").order == Order.GATHER, "Replacement mines")
	barracks = _enemy_site(&"barracks")
	factory = _enemy_site(&"factory")
	barracks.take_damage(9999)
	factory.take_damage(9999)
	var survivors: int = game.enemy_units.size()
	await _frames(400)
	_check(game.enemy_sites == 0 and game.enemy_units.size() == survivors and not game.match_finished, "Destroyed production stops, survivors remain")

	await _start_match()
	for ore in game.deposits.duplicate():
		ore.extract(ore.remaining, &"player")
	await _frames(800)
	_check(game.enemy_units.size() == 3 and game.commander.resources == 10, "Without ore there is no free reinforcement")
	_check(_enemy_site(&"factory").jobs.is_empty() and _enemy_site(&"barracks").jobs.is_empty(), "No unpaid production")

	await _start_match()
	_key(KEY_A)
	_click(game.grid_map.cell_to_world(Vector2i(21,9)))
	await _frames(2400)
	_check(game.match_finished and game.hud._wave.text == "作战胜利", "Counterattack wins the skirmish")
	print("Enemy AI smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
