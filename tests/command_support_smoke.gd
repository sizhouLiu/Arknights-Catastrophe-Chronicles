extends "res://tests/battle_smoke.gd"

func _press(button: Button) -> void:
	var p := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	root.push_input(motion,true)
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.global_position = p
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		root.push_input(e,true)

func _run() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("PlayCheck"):
		push_error("Use a fresh PlayCheck project copy")
		quit(2)
		return
	var meta = root.get_node("MetaProgression")
	meta.commander_skill_points = 3
	for id in ["turrets","originium"]:
		_check(meta.learn(id) and not meta.learn(id),"Single unlock: "+id)
	_check(meta.commander_skill_points==1,"Only charge for successful unlocks")
	game = load("res://scenes/main.tscn").instantiate()
	game.enemy_ai_enabled = false
	root.add_child(game)
	await _frames(4)
	var field = game.field
	var support = field.support
	var grid: RTSGridMap = game.grid_map
	var aim := grid.cell_to_world(Vector2i(12,10))
	var squad = game._all_player_units()
	var pop := grid.population(&"player")
	var enemy: RTSCombatUnit = game.enemy_units[0]
	var adjacent: RTSCombatUnit = game.enemy_units[1]
	var far: RTSCombatUnit = game.enemy_units[3]
	for unit in game.enemy_units:
		unit.set_physics_process(false)
		unit.max_health = 2000.
		unit.health = 2000.
	adjacent.position = enemy.position+Vector3.BACK*1.7
	_press(field.commands.turrets)
	_check(game._mode==&"turrets","Click enters targeting")
	_click(aim,true)
	_check(game._mode==&"" and field.cooldowns.is_empty(),"Right click cancels")
	_press(field.commands.originium)
	_key(KEY_ESCAPE)
	_check(game._mode==&"" and field.cooldowns.is_empty(),"Esc cancels")
	_press(field.commands.turrets)
	field.cast_at(Vector3(999,0,0))
	_check(support.towers.is_empty() and field.cooldowns.is_empty(),"Off-map rejected")
	var blocked := grid.cell_to_world(Vector2i(9,7))
	field.cast_at(blocked)
	_check(support.towers.is_empty() and field.cooldowns.is_empty(),"No pair in walled cell")
	_click(aim)
	_check(support.towers.size()==2 and game._mode==&"","Deploy both at once")
	_check(field.cooldowns.get("turrets")==90. and field.commands.turrets.disabled,"90s cooldown")
	if support.towers.size()!=2:
		quit(1)
		return
	var cells: Array = support.towers.map(func(t): return t.cell)
	_check(cells[0]!=cells[1] and grid.is_occupied(cells[0]) and grid.is_occupied(cells[1]),"Separate reserved footprints")
	_check(grid.population(&"player")==pop and game._all_player_units()==squad,"Not squads or population")
	field.activate("turrets")
	_check(game._mode==&"","Cooldown rejects reactivation")
	var gun = support.towers[0].gun
	var base: MeshInstance3D = gun.yaw.get_parent()
	var rest_z: float = gun.slide.position.z
	var floor_pose := base.global_transform
	_check(base.get_aabb().size.x>2.8 and gun.muzzle.global_position.distance_to(gun.pitch.global_position)>3.9,"Large Bastion base and long barrel")
	_check(gun.muzzle.get_parent()==gun.slide and gun.slide.get_parent()==gun.pitch and gun.pitch.get_parent()==gun.yaw,"Bastion mechanical chain")
	await _frames(30)
	_check(enemy.health==2000.,"No firing during print")
	await _frames(19)
	_check(gun.slide.position.z>rest_z+.05 and base.global_transform.is_equal_approx(floor_pose),"Only the barrel recoils; base stays anchored")
	await _frames(6)
	_check(enemy.health==1898. and adjacent.health==1946.,"Two hits and armor-adjusted splash")
	_check(far.health==2000.,"Out of range")
	var tower_pixel: Vector2 = game.camera.unproject_position(support.towers[0].position+Vector3.UP)
	_check(game._attack_target_at(tower_pixel)==null,"Support does not intercept forced attack picking")
	var age: float = support.towers[0].age
	support._advance_towers(.75+59.99-age)
	_check(support.towers.size()==2,"Alive at 59.99 seconds after printing")
	support._advance_towers(.02)
	_check(support.towers.is_empty() and not grid.is_occupied(cells[0]) and not grid.is_occupied(cells[1]),"Expire after 60 seconds and free terrain")
	field._physics_process(field.cooldowns.turrets)
	_check(not field.commands.turrets.disabled,"Cooldown ends")
	var hp := enemy.health
	var hp_near := adjacent.health
	var friendly: RTSCombatUnit = squad[0]
	friendly.position = enemy.position+Vector3.LEFT*2.
	var friendly_hp := friendly.health
	_press(field.commands.originium)
	_click(enemy.position-Vector3.UP*.65)
	_check(field.cooldowns.get("originium")==120. and is_instance_valid(support.crystal),"Crystal summoned; 120s cooldown")
	await _frames(19)
	_check(enemy.health==hp,"No damage before impact")
	await _frames(24)
	_check(enemy.health==hp-500. and adjacent.health==hp_near-500.,"Single 500 hit despite resistance")
	_check(friendly.health==friendly_hp and far.health==2000.,"No friendly or distant damage")
	await _frames(40)
	_check(not is_instance_valid(support.crystal) and enemy.health==hp-500.,"No residual crystal or repeated hits")
	field._physics_process(field.cooldowns.originium)
	_check(not field.commands.originium.disabled,"Crystal cooldown ends")
	print("Command support: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
