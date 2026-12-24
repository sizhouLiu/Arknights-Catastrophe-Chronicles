extends "res://tests/battle_smoke.gd"

const Effect := OperatorTemplate.Effect
var grid: RTSGridMap
var arena: Node3D

func _reset() -> void:
	if is_instance_valid(arena):
		arena.free()
	arena = Node3D.new()
	root.add_child(arena)
	grid = RTSGridMap.new()
	grid.grid_size = Vector2i(24, 18)
	arena.add_child(grid)
	var spacing := RTSUnitSpacing.new()
	spacing.grid = grid
	arena.add_child(spacing)

func _spawn(kind: String, x: int, z: int, enemy := false) -> RTSCombatUnit:
	var u := RTSCombatUnit.new()
	u.profile = load("res://data/operators/" + kind + ".tres")
	u.grid_map = grid
	u.faction = &"enemy" if enemy else &"player"
	u.position = grid.cell_to_world(Vector2i(x,z), 3.65 if kind == "drone" else 0.65)
	arena.add_child(u)
	return u

func _run() -> void:
	_reset()
	var guard := _spawn("guard", 5,5)
	var heavy := _spawn("defender", 5,5)
	var drone := _spawn("drone", 5,5)
	var start := drone.position
	await _frames(4)
	_check(guard.flat_distance(heavy.position) >= guard.radius() + heavy.radius() - 0.001, "Ground radii separate coincident units")
	_check(drone.position == start, "Independent flight layer")
	_check(not guard.set_target(drone,true), "Forced attack still checks air capability")
	heavy.take_damage(40, Effect.PHYSICAL, 14)
	_check(heavy.health == 326, "Flat penetration before physical defense")
	heavy.take_damage(10, Effect.PHYSICAL, 100)
	_check(heavy.health == 316, "Penetration cannot turn defense negative")
	heavy.take_damage(40, Effect.ARTS, 100)
	_check(heavy.health == 284, "Arts ignores penetration")
	await _frames(290)
	_check(heavy.health == 284, "No in-combat regeneration")
	await _frames(70)
	_check(absf(heavy.health - 287) < 0.1, "Regeneration after five peaceful seconds")
	heavy.health = 359.9
	await _frames(5)
	_check(heavy.health == heavy.max_health, "Regen clamps to max HP")

	_reset()
	heavy = _spawn("defender", 8,8)
	var targets: Array[RTSCombatUnit] = []
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var attacker := _spawn("raider",8+d.x,8+d.y,true)
		attacker.command_move(grid.cell_to_world(Vector2i(8,8) - d * 3))
		targets.append(attacker)
	await _frames(3)
	_check(heavy.holding.size() == 3 and not targets[3].blocked_by, "Three attackers pinned, fourth free")
	var pinned := targets[0]
	var at := pinned.position
	await _frames(25)
	_check(pinned.position == at and heavy.health < heavy.max_health, "Pinned attacker stops and fights")
	heavy.sp = heavy.profile.sp_cost
	_check(heavy.activate_skill() and heavy.block_limit() == 5, "Fortify expands capacity")
	var hp := heavy.health
	heavy.take_damage(40)
	_check(heavy.health == hp - 5, "Fortified defense")
	pinned.command_move(grid.cell_to_world(Vector2i(3,8)))
	await _frames(5)
	_check(not pinned.blocked_by and pinned.position.x < at.x, "Can retreat from block")
	var captive := targets[1]
	at = captive.position
	heavy.take_damage(9999)
	await _frames(10)
	_check(not captive.blocked_by and captive.position != at, "Defender death releases held units")

	_reset()
	var tank := _spawn("tank",6,8)
	var foe := _spawn("raider",6,5,true)
	var nearby := _spawn("raider",7,5,true)
	var ally := _spawn("sniper",5,5)
	var distant := _spawn("raider",8,5,true)
	drone = _spawn("drone",6,5,true)
	for u in [foe,nearby,distant,drone]:
		u.set_physics_process(false)
	_check(not tank.set_target(drone), "Tank cannot shoot aircraft")
	_check(tank.set_target(foe), "Tank can target ground")
	await _frames(10)
	_check(tank.windup_left > 0 and foe.health == foe.max_health, "Windup delays first shot")
	tank.command_move(grid.cell_to_world(Vector2i(6,9)))
	await _frames(6)
	_check(tank.windup_left == 0 and foe.health == foe.max_health, "Moving interrupts pending shot")
	_check(absf(tank.rotation.y) > 0 and absf(tank.rotation.y) < 0.3 and tank.position == grid.cell_to_world(Vector2i(6,8),0.65), "Tank turns before driving")
	tank.set_target(foe)
	await _frames(45)
	_check(foe.health == foe.max_health - 95, "Direct hit exactly once with penetration")
	_check(nearby.health == nearby.max_health - 57, "60 percent splash in radius")
	_check(ally.health == ally.max_health and drone.health == drone.max_health and distant.health == distant.max_health, "Blast excludes friends, air and distant enemies")
	foe.take_damage(9999)
	nearby.take_damage(9999)
	distant.take_damage(9999)
	_check(tank._acquire_enemy() == null and ally._acquire_enemy() == drone, "Auto-acquisition filters by air capability")
	_check(ally.set_target(drone), "Sniper can target aircraft")
	await _frames(35)
	_check(drone.health < drone.max_health, "Real anti-air hit")

	_reset()
	var caster := _spawn("caster",5,8)
	foe = _spawn("raider",5,5,true)
	nearby = _spawn("raider",7,5,true)
	foe.set_physics_process(false)
	nearby.set_physics_process(false)
	caster.sp = 12
	caster.activate_skill()
	caster.set_target(foe)
	await _frames(30)
	_check(absf(nearby.health - (235.0 - 47.0 * 0.6 * 0.85)) < 0.01, "Overload extends arts splash and applies resistance")
	_reset()
	guard = _spawn("guard", 5,5)
	foe = _spawn("raider", 5,4,true)
	foe.set_physics_process(false)
	guard.sp = 12
	guard.activate_skill()
	guard.set_target(foe)
	await _frames(18)
	_check(absf(foe.health - (235.0 - (34.0 * 1.6 - 4.0))) < 0.01, "Strike increases attack before defense")
	guard.cancel_order()
	var medic := _spawn("medic", 5,7)
	medic.sp = 12
	medic.activate_skill()
	guard.take_damage(100)
	await _frames(15)
	_check(guard.health == 162, "First aid doubles healing")
	var sniper := _spawn("sniper", 6,7)
	sniper.sp = 12
	sniper.activate_skill()
	sniper.set_target(foe)
	hp = foe.health
	await _frames(38)
	_check(foe.health == hp - 48, "Rapid fire lands two shots inside one normal cooldown")
	sniper.cancel_order()
	var specialist := _spawn("specialist", 7,6)
	specialist.sp = 12
	specialist.activate_skill()
	specialist.set_target(foe)
	await _frames(25)
	_check(foe.speed_multiplier == 0.25, "Snare strengthens slow")
	arena.free()

	game = load("res://scenes/main.tscn").instantiate()
	game.enemy_ai_enabled = false
	root.add_child(game)
	await _frames(10)
	var squad: Array[RTSCombatUnit] = game._all_player_units()
	_check(not squad[0].activate_skill() and game.hud._buttons[&"skill"].disabled, "Insufficient SP")
	await _frames(721)
	_key(KEY_Q)
	_check(squad.all(func(u): return u.skill_left > 0 and u.sp == 0), "Q casts all ready skills")
	_check(not squad[0].activate_skill(), "Cannot recast active skill")
	var ore: OreDeposit = game.deposits[0]
	squad[0].position = game.grid_map.cell_to_world(ore.cell + Vector2i.LEFT,0.65)
	squad[0].command_gather(ore)
	await _frames(65)
	_check(game.resources == 110, "Vanguard skill doubles extraction")
	await _frames(320)
	_check(squad[2].skill_left == 0 and squad[2].block_limit() == 3 and squad[2].sp > 0, "Buff expires and SP resumes")
	grid = game.grid_map
	grid.player_limit = 12
	var factory: RTSFacility = game._new_site(game.PLANS[1])
	factory.deploy(Vector2i(10,12))
	var barracks: RTSFacility = game._new_site(game.PLANS[0])
	barracks.deploy(Vector2i(13,12))
	game._select_site(factory)
	_key(KEY_2)
	_check(grid.population(&"player") == 12 and factory.jobs.size() == 1, "Tank reserves four population")
	game._select_site(barracks)
	var funds: int = game.resources
	_key(KEY_1)
	_check(game.resources == funds and barracks.jobs.is_empty(), "Cannot overbook a second queue")
	factory.cancel_last()
	_check(grid.population(&"player") == 8, "Refund releases population")
	_key(KEY_1)
	barracks.take_damage(9999)
	_check(grid.population(&"player") == 8, "Destroyed queue releases capacity")
	squad[2].take_damage(9999)
	_check(grid.population(&"player") == 6, "Casualties free population")
	grid.enemy_limit = 4
	var hostile: RTSFacility = game._new_site(game.PLANS[0], &"enemy")
	_check(not hostile.enqueue(EnemyCommander.WORKER), "Enemy must respect own population cap")
	print("Tactics smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
