extends "res://tests/battle_smoke.gd"

# This suite runs in a disposable user profile. Refuse to award test loot to an actual player.
func _run() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("PlayCheck"):
		push_error("Run from a temporary project copy with config/name=PlayCheck<unique suffix>")
		quit(2)
		return
	var meta = root.get_node("MetaProgression")
	var start: int = meta.production_start
	_check(meta.collect(start-30).is_empty(),"No clock rollback credit")
	_check(meta.collect(start+599).is_empty(),"No partial batch")
	_check(meta.collect(start+604).combat_record==2,"First batch")
	_check(meta.collect(start+604).is_empty(),"No double collection")
	_check(meta.collect(start+999999).lmd==21600,"Twelve-hour cap")
	_check(meta.collect(start+999999).is_empty(),"Drop overflow")
	meta.production_start = int(Time.get_unix_time_from_system())-602
	var balance: int = meta.materials.combat_record
	meta.improve("dorm")
	_check(meta.materials.combat_record == balance+2 and meta.output("dorm")==4,"Settle before upgrade")
	meta.improve("dorm")
	meta.improve("factory")
	_check(meta.room_level("factory")==1,"Power gate")
	meta.improve("power")
	meta.improve("factory")
	_check(meta.room_level("factory")==2,"Upgrade power")
	_check(meta.upgrade_operator("先锋") and meta.upgrade_operator_skill("先锋"),"Train and promote")
	_check(meta.complete_battle(true,4,5).is_empty(),"Locked mission")
	_check(not meta.complete_battle(false,0,0).first and meta.cleared==0,"No unlock on loss")
	meta.commander_skill_points = meta.SKILLS.size()
	for id in meta.SKILLS: _check(meta.learn(id),"Learn "+id)
	for index in 6:
		var instance = load("res://scenes/main.tscn").instantiate()
		instance.mission = index
		change_scene_to_node(instance)
		await scene_changed
		game = current_scene
		await _frames(4)
		_check(not game.match_finished and game.level.title==meta.Campaign.MAPS[index],"Start %d"%index)
		var units = game._all_player_units()
		if index==0:
			var v = units[0]
			_check(v.profile.max_hp==game.ROSTER[0].max_hp+6 and v.profile.sp_per_second>game.ROSTER[0].sp_per_second,"Applied training")
			_check(game.resources==110 and game.headquarters.max_health==game.BASE.max_health+50,"Applied passives")
			game.field.activate("supply")
			game.field.activate("supply")
			_check(game.resources==130,"Support cooldown")
			v.take_damage(25)
			game.field.activate("aid")
			_check(v.health==v.max_health,"First aid")
			var speed: float = v.move_speed
			game.field.activate("focus")
			_check(v.move_speed>speed,"Boost")
			game.field._physics_process(11)
			_check(is_equal_approx(speed,v.move_speed),"Boost expiry")
			_key(KEY_B)
			_key(KEY_D)
			await _frames(4)
			game.field.activate("reinforce")
			_check(game._all_player_units().size()==8,"HQ reinforcement")
			var enemy = game.enemy_units[0]
			enemy.position = v.position+Vector3.RIGHT*2
			game.grid_map.vision.refresh(game.get_children())
			enemy.visible = true
			game.field.activate("strike")
			_check(enemy.health<enemy.max_health,"Strike visible target")
			_key(KEY_1)
			_click(game.grid_map.cell_to_world(Vector2i(1,14)))
		elif index==1:
			game._on_mined(60,&"enemy")
			_check(game.field.mined==0,"Exclude enemy ore")
			game._on_mined(60,&"player")
		elif index==2:
			game.commander.wave=2
			game.enemy_defeated_total=6
		elif index in [3,4]:
			for site in game.facilities.duplicate():
				if site.faction==&"enemy":
					site.take_damage(99999)
					if index==3: break
			if index==4:
				for u in game.enemy_units.duplicate(): u.take_damage(99999)
		else:
			for i in 3: units[i].position=Vector3(i*2,.65,3)
			_check(not game.field.won(15,units,false),"Hold partial")
			units[0].position=Vector3(22,.65,0)
			_check(not game.field.won(16,units,false) and game.field.held==0,"Hold interrupted")
			units[0].position=Vector3(0,.65,3)
			game.field.held=29.99
		await _frames(6)
		_check(game.match_finished and meta.cleared==index+1,"Clear mission %d"%index)
		var chips: int = meta.materials.ori_chip
		await _frames(3)
		_check(meta.materials.ori_chip==chips,"Pay once")
	var repeat: Dictionary = meta.complete_battle(true,1,0)
	_check(not repeat.first and repeat.xp<100 and meta.cleared==6,"Replay payout")
	var copy = load("res://scripts/meta/progression.gd").new()
	copy.load_progress()
	_check(copy.cleared==6 and copy.rank_of("focus")==1 and copy.room_level("factory")==2 and copy.get_operator_level("先锋")==2,"Persistent save")
	copy.free()
	print("Campaign smoke: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
