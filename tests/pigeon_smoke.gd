extends "res://tests/battle_smoke.gd"

var shots: Array[Vector3] = []

func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.enemy_ai_enabled = false
	root.add_child(game)
	await _frames(5)
	var pad: RTSFacility = game._new_site(game.PLANS[2])
	_check(pad.deploy(Vector2i(8,12)),"Assembly pad placed")
	game._select_site(pad)
	var funds: int = game.lungmen_coins
	var pop: int = game.grid_map.population(&"player")
	_key(KEY_1)
	_check(pad.jobs.size()==1 and game.lungmen_coins==funds-18,"Queue Pigeon for 18 LMD")
	await _frames(245)
	var drone: RTSCombatUnit
	for u in game._all_player_units():
		if u.airborne: drone=u
	_check(drone!=null and drone.model is RTSCombatUnit.Pigeon,"Rigged drone produced")
	if not drone: quit(1); return
	var rig = drone.model
	_check(game.grid_map.population(&"player")==pop+2,"Two population reserved")
	var rotors := {}
	for id in ["FrontL","FrontR","RearL","RearR"]:
		rotors[id] = rig.frame.get_node(id).basis
	await _frames(5)
	for id in rotors:
		_check(not rig.frame.get_node(id).basis.is_equal_approx(rotors[id]),"Propeller "+id)
	_check(rig.flight.current_animation=="Idle" and not rig.weapon.is_playing(),"Idle has no gunfire")
	var start := drone.position
	_check(drone.command_move(game.grid_map.cell_to_world(Vector2i(9,5))),"Command across obstacles")
	await _frames(18)
	_check(drone.position.distance_to(start)>1 and rig.rotation.x<-.04,"Forward pitch in flight")
	await _frames(146)
	_check(game.grid_map.world_to_cell(drone.position)==Vector2i(9,5) and is_equal_approx(drone.position.y,3.65),"Clears wall at flight altitude")
	var enemy: RTSCombatUnit=game.enemy_units[0]
	enemy.set_physics_process(false)
	enemy.position=drone.position+Vector3(4,-3,0)
	drone.action_effect.connect(func(p,_end,_tint):shots.append(p))
	_check(drone.set_target(enemy),"Accept ground target")
	var hp := enemy.health
	for i in 50:
		await physics_frame
		if not shots.is_empty():break
	_check(shots.size()==1 and enemy.health==hp-24,"One ground hit per burst: 28 - (9 - 5)")
	_check(rig.flight.current_animation=="Idle" and rig.weapon.is_playing(),"Rotors and gun run concurrently")
	_check(shots.size()>0 and shots[0].distance_to(drone.position)>.65 and rig.pitch.rotation.x<-.28,"Belly muzzle aims down")
	drone.cancel_order()
	await _frames(28)
	_check(not rig.weapon.is_playing() and rig.muzzle.scale.x<.01,"Burst ends with muzzle dark")
	var air: RTSCombatUnit=game._spawn(game.PLANS[2].products[0],Vector2i(12,5),&"enemy")
	air.set_physics_process(false)
	_check(air.model.frame.material_override!=rig.frame.material_override,"Independent team finishes")
	_check(drone.set_target(air),"Accept air target")
	await _frames(29)
	_check(air.health==air.max_health-28 and shots.size()==2,"Air burst once")
	_check(absf(rig.pitch.rotation.x)<.21,"Level aim against another drone")
	air.visible=false
	air.take_damage(9999)
	_check(not air.model._dying,"Hidden loss does not reveal wreck")
	drone.take_damage(9999)
	await _frames(5)
	_check(not is_instance_valid(drone) and rig.flight.current_animation=="Death","Wreck survives unit removal")
	_check(game.grid_map.population(&"player")==pop,"Death releases population immediately")
	await _frames(98)
	_check(rig._hit and absf(rig.global_position.y-rig.REST_HEIGHT)<.05,"Impact at ground")
	await _frames(122)
	_check(not is_instance_valid(rig),"Wreck removed")
	print("Pigeon: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
