extends SceneTree

# godot --headless --fixed-fps 60 --script tests/battle_smoke.gd
const Order := RTSCombatUnit.Order
var game
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _frames(count: int) -> void:
	for i in count:
		await physics_frame

func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	for down in [true, false]:
		key.pressed = down
		root.push_input(key, true)

func _click(point: Vector3, right := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	event.position = game.camera.unproject_position(point)
	event.global_position = event.position
	for down in [true, false]:
		event.pressed = down
		root.push_input(event, true)

func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.enemy_ai_enabled = false  # Isolate the fixed training encounter.
	root.add_child(game)
	await _frames(4)
	var squad: Array[RTSCombatUnit] = game._all_player_units()
	var roles := {}
	for unit in squad:
		roles[unit.profile.title] = unit
	_check(roles.size() == 7, "Seven distinct roles")
	var guard: RTSCombatUnit = roles["近卫"]
	var tank: RTSCombatUnit = roles["重装"]
	var worker: RTSCombatUnit = roles["先锋"]
	for title in ["狙击", "术士", "医疗", "特种"]:
		_check(roles[title].max_health == guard.max_health * 0.6, title + " HP ratio")
	_check(tank.max_health > guard.max_health and tank.move_speed < guard.move_speed, "Tank tradeoff")
	guard.take_damage(40)
	_check(guard.health == 170, "Flat physical defense")
	guard.take_damage(40, OperatorTemplate.Effect.ARTS)
	_check(guard.health == 134, "Percent arts resistance")
	await _frames(20)
	_check(guard.health == 160, "Medic healed a nearby injured ally")
	var ore: OreDeposit = game.deposits[0]
	var cell := ore.cell
	_click(guard.global_position)
	_click(ore.global_position, true)
	_check(game.selected_units == [guard] and guard.order == Order.IDLE and game.hud._buttons[&"gather"].disabled, "Non-gatherer rejected")
	_key(KEY_F)
	_click(ore.global_position, true)
	_check(worker.order == Order.GATHER and guard.order == Order.IDLE, "Smart gather")
	await _frames(45)
	_check(game.resources == 100, "No remote extraction")
	await _frames(135)
	_check(game.resources > 100 and game.resources + ore.remaining == 160, "Resource transfer")
	_key(KEY_S)
	var paused: int = game.resources
	await _frames(75)
	_check(game.resources == paused and worker.order == Order.IDLE, "Stop interrupts gathering")
	_key(KEY_G)
	_click(ore.global_position)
	await _frames(780)
	_check(game.resources == 160 and game.deposits.size() == 2 and game.grid_map.is_walkable(cell), "Finite deposit released")
	_check(worker.order == Order.IDLE and game.hud._counts[0].text == "160", "Gather completion and HUD")
	_key(KEY_B)
	_key(KEY_D)
	_key(KEY_1)
	_click(game.grid_map.cell_to_world(Vector2i(2, 14)))
	_key(KEY_F)
	_check(game.resources == 135 and game.placed_buildings == 2, "Resources spendable")
	var enemy: RTSCombatUnit = game.enemy_units[0]
	_key(KEY_A)
	_click(enemy.global_position)
	_check(guard.order == Order.FOCUS and guard.target == enemy, "A + enemy focuses")
	_key(KEY_S)
	var point: Vector3 = game.grid_map.cell_to_world(Vector2i(21, 11))
	_key(KEY_A)
	_click(point)
	_check(squad.all(func(u): return u.order == Order.ADVANCE), "A + ground advances")
	var slowed := false
	var tanked := false
	var healed := false
	var lowest := tank.health
	for tick in 1650:
		await physics_frame
		for foe in game.enemy_units:
			if is_instance_valid(foe):
				slowed = slowed or foe.speed_multiplier < 1.0
				tanked = tanked or (foe.target == tank and tank.health < tank.max_health)
		lowest = minf(lowest, tank.health)
		healed = healed or tank.health > lowest
	_check(slowed, "Specialist slow")
	_check(tanked, "Defender drew fire")
	_check(healed, "Medic supported tank")
	_check(game._living_enemy_count() == 0 and game.resources == 195, "Cleared four enemies")
	for unit in squad:
		_check(is_instance_valid(unit) and unit.order == Order.IDLE and game.grid_map.world_to_cell(unit.global_position) == game.grid_map.world_to_cell(unit.destination), "Resumed advance to assigned cell")
	print("Battle smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
