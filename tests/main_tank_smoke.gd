extends "res://tests/battle_smoke.gd"

var fired: Array[Vector3] = []

func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.enemy_ai_enabled = false
	root.add_child(game)
	await _frames(5)
	var factory: RTSFacility = game._new_site(game.PLANS[1])
	_check(factory.deploy(Vector2i(8,12)),"Deploy vehicle factory")
	game._select_site(factory)
	_key(KEY_2)
	_check(factory.jobs.size()==1 and factory.jobs[0].title=="主战坦克", "Order the renamed main tank")
	await _frames(490)
	var tank: RTSCombatUnit
	for u in game._all_player_units():
		if u.profile.chassis == OperatorTemplate.Chassis.TANK: tank = u
	_check(tank != null,"Tank exits factory")
	if not tank:
		quit(1)
		return
	tank.cancel_order()
	var rig = tank.model
	var hull: Transform3D = rig.hull.global_transform
	var bearing: Vector3 = rig.turret.global_position
	var enemy: RTSCombatUnit = game.enemy_units[0]
	enemy.set_physics_process(false)
	enemy.position = tank.position+Vector3.RIGHT*6
	var before := enemy.health
	tank.action_effect.connect(func(origin, _end, _tint): fired.append(origin))
	_check(tank.set_target(enemy),"Lock broadside target")
	await _frames(20)
	_check(absf(rig.turret.rotation.y)>.3 and rig.hull.global_transform.is_equal_approx(hull),"Turret traverses without pivoting chassis")
	_check(fired.is_empty() and enemy.health==before,"No damage during traverse")
	for i in 100:
		if fired.size()>0: break
		await physics_frame
	_check(fired.size()==2 and enemy.health==before-95,"Two barrels, one damage event")
	await _frames(3)
	_check(rig.guns[0].position.z>.1 and rig.guns[1].position.z>.1,"Both barrels recoil")
	await _frames(26)
	_check(absf(rig.guns[0].position.z)<.001 and absf(rig.guns[1].position.z)<.001,"Guns return to battery")
	for direction in [Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]:
		enemy.position = tank.position+direction*6
		await _frames(60)
		var axis := (enemy.position-bearing).normalized()
		_check(bearing.is_equal_approx(rig.turret.global_position) and rig.hull.global_transform.is_equal_approx(hull),"Fixed turret bearing and chassis")
		for muzzle in rig.muzzles:
			_check(-muzzle.global_basis.z.dot(axis)>.995 and (muzzle.global_position-bearing).normalized().dot(axis)>.96,"Muzzle orbits bearing and points at target")
	# A rotated parent must not apply world yaw a second time.
	tank.cancel_order()
	tank.rotation.y = 1.22
	var elevated := tank.position + Vector3(3,1.15,-5)
	for i in 130:
		rig.aim(elevated,deg_to_rad(110.)/60.)
	_check(is_equal_approx(tank.rotation.y,1.22) and rig.cradle.rotation.x>0.,"Raise both guns without turning the hull")
	var aim_dir: Vector3 = (elevated-rig.cradle.global_position).normalized()
	for tip in rig.muzzles:
		_check(-tip.global_basis.z.dot(aim_dir)>.999,"Correct world aim after hull rotation")
	var pop: int = game.grid_map.population(&"player")
	tank.take_damage(9999)
	await _frames(4)
	_check(not is_instance_valid(tank) and is_instance_valid(rig) and rig.wreck,"Only the wreck remains")
	_check(game.grid_map.population(&"player")==pop-4,"Population released immediately")
	await _frames(20)
	_check(rig.turret.position.y>.7,"Turret lifted by explosion")
	await _frames(173)
	_check(not is_instance_valid(rig),"Wreck cleaned up")
	print("Main tank: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
