extends "res://tests/battle_smoke.gd"

var shots: Array[Vector3] = []

func _wait_shot(unit: RTSCombatUnit, target: RTSCombatUnit) -> void:
	shots.clear()
	_check(unit.set_target(target),"Accept attack order")
	for i in 90:
		await physics_frame
		if not shots.is_empty(): break

func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.enemy_ai_enabled = false
	root.add_child(game)
	await _frames(5)
	var factory: RTSFacility = game._new_site(game.PLANS[1])
	_check(factory.deploy(Vector2i(8,12)),"Deploy heavy factory")
	game._select_site(factory)
	var funds: int = game.lungmen_coins
	_key(KEY_1)
	_check(factory.jobs.size()==1 and game.lungmen_coins==funds-22,"Queue scout for 22 LMD")
	await _frames(310)
	var scout: RTSCombatUnit
	for unit in game._all_player_units():
		if unit.profile.chassis==OperatorTemplate.Chassis.ASSAULT: scout=unit
	_check(scout != null,"Scout produced")
	if not scout:
		quit(1)
		return
	var rig = scout.model
	_check(rig.wheels.size()==8,"Eight axle pivots")
	scout.action_effect.connect(func(origin,_end,_tint): shots.append(origin))
	scout.position = game.grid_map.cell_to_world(Vector2i(12,12),.65)
	var start := scout.position
	scout.command_move(start+Vector3.FORWARD*3)
	await _frames(10)
	_check(scout.position.distance_to(start)>.2,"Scout drives")
	for wheel in rig.wheels:
		_check(not wheel.basis.is_equal_approx(Basis.IDENTITY),"Wheel rolls: "+wheel.name)
	scout.cancel_order()
	var enemy: RTSCombatUnit = game.enemy_units[0]
	enemy.set_physics_process(false)
	enemy.position = scout.position+Vector3.RIGHT*5
	var hull := scout.global_transform
	var ground_hp := enemy.health
	var rest: float = rig.guns[0].position.z
	await _wait_shot(scout,enemy)
	# 33 attack - (9 defense - 7 penetration) = 31, not two hits.
	_check(shots.size()==2 and enemy.health==ground_hp-31,"Paired main gun with one armored hit")
	_check(hull.is_equal_approx(scout.global_transform),"Hull fixed during traverse")
	_check(absf(rig.turret.rotation.y)>1.4 and rig.remote.get_parent()==rig.turret,"Turret carries the roof station")
	await _frames(3)
	_check(rig.guns[0].position.z>rest+.03 and rig.guns[1].position.z>rest+.03,"Paired recoil")
	scout.cancel_order()
	await _frames(20)
	_check(is_equal_approx(rig.guns[0].position.z,rest),"Original barrel offset restored")
	var air: RTSCombatUnit = game._spawn(load("res://data/operators/drone.tres"),Vector2i(12,13),&"enemy")
	air.set_physics_process(false)
	air.position = scout.position+Vector3(0,3,4)
	var turret_pose: Transform3D = rig.turret.global_transform
	var aa_rest: float = rig.cannon.position.z
	await _wait_shot(scout,air)
	_check(shots.size()==1 and air.health==air.max_health-33,"Single AA shot")
	_check(turret_pose.is_equal_approx(rig.turret.global_transform),"Independent roof traverse")
	var tip: Node3D = rig.aa_muzzles[0]
	_check(-tip.global_basis.z.dot((air.position-tip.global_position).normalized())>.995,"Elevated AA barrel points at aircraft")
	await _frames(2)
	_check(rig.cannon.position.z>aa_rest+.01,"Roof cannon recoil")
	var pop: int = game.grid_map.population(&"player")
	scout.take_damage(9999)
	await _frames(4)
	_check(not is_instance_valid(scout) and rig.wreck and game.grid_map.population(&"player")==pop-2,"Destruction releases population")
	await _frames(185)
	_check(not is_instance_valid(rig),"Wreck expires")
	print("Scout: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
