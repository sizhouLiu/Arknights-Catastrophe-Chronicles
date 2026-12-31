extends "res://tests/battle_smoke.gd"

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = current_scene
	await _frames(6)
	var doc: RTSLevel = game.level
	_check(doc.district == "sector07" and doc.title == RTSLevel.DEFAULT,"City opens by default")
	_check(RTSLevel.decode(doc.copy().encode()).district == doc.district,"Style survives edit and save")
	var city := game.get_node("Sector07") as Node3D
	var lots := 0
	for node in city.get_children():
		if node is MultiMeshInstance3D and node.multimesh.mesh == city._meshes.Rift:
			lots += node.multimesh.instance_count
	_check(lots > 2,"Crystal breach mesh appears on several city blocks")
	var hq: RTSFacility = game.headquarters
	_check(hq.model.has_node("Kestrel_07"), "Kestrel landship rig")
	_check(game.deposits[0].has_node("Shard"), "Resource cluster attached to gathering logic")
	var bodies := {}
	for unit in game.selected_units:
		var operator = unit.model.operator
		_check(operator.body.skin != null and operator.rig.get_bone_count() >= 20,"Rigged player model")
		bodies[operator.body.mesh] = true
	_check(bodies.size() == 7,"Distinct crew silhouettes")
	var pose: Transform3D = game.camera.transform
	var timer: float = game.commander.next_attack
	_key(KEY_F4)
	await _frames(6)
	_check(not game.can_process() and timer == game.commander.next_attack, "Inspection pauses the match")
	_check(not game.get_node("Interface").visible and game.camera.transform != pose,"Clean scene view")
	var city_shot: Transform3D = game.camera.transform
	_key(KEY_RIGHT)
	_check(game.camera.transform != city_shot,"Inspect ruined apartments")
	_key(KEY_RIGHT)
	_check(game.camera.position.distance_to(hq.position) < 12,"Inspect ship")
	_key(KEY_ESCAPE)
	_check(game.can_process() and game.camera.transform == pose and game.get_node("Interface").visible,"Return to battle")
	_key(KEY_B)
	_key(KEY_D)
	await _frames(62)
	_check(not hq.mobile and hq.model.has_node("Kestrel_07"), "Landship deployed")
	_check(hq.model.deployed, "Deployment animation completes")
	_key(KEY_D)
	_check(hq.mobile and not hq.model.deployed,"Repack the ship")
	_key(KEY_F2)
	_key(KEY_F4)
	_check(game.editor.visible and not game.can_process(), "Editor keeps input focus")
	_key(KEY_F2)
	await _frames(4)
	_check(game.can_process(),"Editor resumes normally")
	print("District smoke: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
