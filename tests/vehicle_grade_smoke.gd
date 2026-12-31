extends "res://tests/battle_smoke.gd"

func _run() -> void:
	var doc := RTSLevel.blank(Vector2i(48,36))
	for x in range(17,30):
		for z in range(9,25): doc.highlands[Vector2i(x,z)] = true
	for z in range(13,20): doc.set_ramp(Vector2i(16,z),Vector2i(17,z),true)
	game = load("res://scenes/main.tscn").instantiate()
	game.level = doc
	game.enemy_ai_enabled = false
	root.add_child(game)
	await _frames(6)
	var grid: RTSGridMap = game.grid_map
	var start := Vector2i(14,16)
	var end := Vector2i(19,16)
	var foot := grid.cell_to_world(start)
	var summit := grid.cell_to_world(end)
	for i in 3:
		var unit: RTSUnitAgent
		var body: Node3D
		var nose := Vector3.FORWARD
		if i==2:
			unit = game.headquarters
			unit.position = foot
			body = game.headquarters.model.rig
			nose = Vector3.LEFT
		else:
			unit = game._spawn(game.PLANS[1].products[i],start,&"player")
			body = unit.model
			unit.rotation.y = -PI/2
		await _frames(4)
		for up in [true,false]:
			var goal := summit if up else foot
			_check(unit.move_to(goal),"Route through marked ramp")
			var peak := 0.0
			var step := 0.0
			var last := 0.0
			var suspension := 0.0
			for _frame in 480:
				if not unit.is_moving(): break
				await physics_frame
				var angle := rad_to_deg(asin(clampf((body.global_basis.orthonormalized()*nose).y,-1,1)))
				peak = maxf(peak,angle if up else -angle)
				step = maxf(step,absf(last-angle))
				last = angle
				if i==0:
					for wheel in unit.model.wheels:
						suspension = maxf(suspension,absf(wheel.position.y-.2464))
			await _frames(4)
			print("ride ",i," uphill=",up," peak=",snappedf(peak,.1)," max step=",snappedf(step,.1))
			_check(unit.position.distance_to(goal+Vector3.UP*unit.terrain_offset)<.02,"Arrive at other end")
			_check(peak>11 and peak<35,"Nose follows route")
			_check(step<6,"No abrupt pitch change")
			_check(body.global_basis.y.normalized().is_equal_approx(Vector3.UP),"Level on flat ground")
			_check(unit.global_basis.y.is_equal_approx(Vector3.UP),"No physics-root tilt")
			_check(absf(unit.position.y-unit.terrain_offset-goal.y)<.01,"Navigation altitude unchanged")
			if i==0: _check(suspension>.02,"Independent axle travel")
		if i<2:
			unit.position = (grid.cell_to_world(Vector2i(16,16))+grid.cell_to_world(Vector2i(17,16)))*.5+Vector3.UP*.65
			unit.rotation.y = -.84
			await _frames(5)
			_check(absf(body.basis.x.y)>.1 and absf(body.basis.z.y)>.1,"Stopped diagonally: pitch and roll")
			unit.position.z += grid.cell_size*.5
			await _frames(3)
			_check(absf(body.basis.z.y)>.1,"No flat spot on seam of parallel ramps")
			unit.position = grid.cell_to_world(Vector2i(16,11),.65)
			await _frames(3)
			_check(body.basis.is_equal_approx(Basis.IDENTITY),"Ignore adjacent sheer bank")
			unit.free()
		else:
			_check(game.headquarters.deploy(Vector2i(12,14)),"Deploy after crossing")
			_check(body.basis.orthonormalized().is_equal_approx(Basis.IDENTITY),"Deployed HQ level")
	print("Vehicle grade: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
