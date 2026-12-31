class_name RTSCombatUnit
extends RTSDamageable

signal action_effect(start: Vector3, end: Vector3, color: Color)
signal gathering_failed
signal area_effect(center: Vector3, radius: float, color: Color)

const Pigeon := preload("res://scripts/art/pigeon.gd")
const MainTank := preload("res://scripts/art/main_tank.gd")
const Skill := OperatorTemplate.Skill
const REGEN_DELAY := 5.0
var sp := 0.0
var skill_left := 0.0
var blocked_by: RTSCombatUnit
var holding: Array[RTSCombatUnit] = []
var _progress_check := 0.0
var _last_waypoint := Vector3.INF
var _last_distance := INF
var _peace_time := 0.0
var _preparing: RTSDamageable
var windup_left := 0.0
var model: Node3D
var _follow_through := 0.0

func _process(delta: float) -> void:
	if not model or not profile or not is_physics_processing():
		return
	var progress := 1.0 - windup_left / profile.windup if windup_left > 0 else 0.0
	_follow_through = maxf(0.0, _follow_through - delta * 6.0)
	if profile.chassis == OperatorTemplate.Chassis.INFANTRY:
		model.rotation.x = 0.18 * progress - 0.28 * _follow_through
		model.position.z = -0.26 * _follow_through if attack_range < 3 else 0.10 * _follow_through

enum Order { IDLE, MOVE, ADVANCE, FOCUS, GATHER }
const Effect := OperatorTemplate.Effect
const SCAN_TIME := 0.18
const ALERT_RANGE := 10.0

@export var profile: OperatorTemplate

@export var attack_damage: float = 12.0
@export var attack_range: float = 3.4
@export var attack_interval: float = 0.8

var target: RTSDamageable
var guard_when_idle := false
var _attack_timer := 0.0
var order := Order.IDLE
var destination: Vector3
var deposit: OreDeposit
var gather_progress := 0.0
var _scan_timer := 0.0
var _engaged := false
var _supporting := false
var _turning_to_patient := false
var _slow_timer := 0.0
var _mining_revision := -1
var _selection_marker: MeshInstance3D

func _ready() -> void:
	terrain_offset = 0.65
	if profile:
		sight_range = profile.sight_range
		airborne = profile.chassis == OperatorTemplate.Chassis.DRONE
		max_health = profile.max_hp
		attack_damage = profile.power
		attack_interval = profile.interval
		attack_range = profile.reach
		move_speed = profile.speed
	super._ready()
	add_to_group(&"combat_units")
	_selection_marker = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = radius()+0.08
	ring.outer_radius = radius()+0.16
	ring.rings = 32
	ring.ring_segments = 6
	_selection_marker.mesh = ring
	_selection_marker.position.y = -0.57
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("62edcb")
	material.emission_enabled = true
	material.emission = Color("37e5c7")
	material.emission_energy_multiplier = 0.8
	_selection_marker.material_override = material
	_selection_marker.visible = false
	add_child(_selection_marker)

func cancel_order() -> void:
	stop()
	_clear_order()

func _clear_order() -> void:
	_last_waypoint = Vector3.INF
	_last_distance = INF
	_progress_check = 0.0
	_interrupt()
	target = null
	deposit = null
	order = Order.IDLE
	_engaged = false
	_supporting = false
	gather_progress = 0.0
	_scan_timer = 0.0

func command_move(goal: Vector3, aggressive := false) -> bool:
	var next_order := Order.ADVANCE if aggressive else Order.MOVE
	# During attack-move the active path may point at an enemy, not the order goal.
	if order == next_order and Vector2(destination.x-goal.x,destination.z-goal.z).length_squared() < 0.0001:
		return true
	# Only replace the current order once the formation slot is reachable.
	if not move_to(goal):
		return false
	_clear_order()
	order = next_order
	destination = _move_goal
	return true

func set_target(actor: RTSDamageable, force_friendly := false) -> bool:
	if not is_instance_valid(actor) or not actor.is_alive() or actor == self:
		return false
	if not actor.visible_to(faction) or (not can_hit(actor) and not _medic()):
		return false
	if actor.faction == faction:
		if not force_friendly or (profile and profile.effect == Effect.HEAL):
			return false
	if order == Order.FOCUS and target == actor:
		return true
	cancel_order()
	order = Order.FOCUS
	target = actor
	return true

func command_gather(ore: OreDeposit) -> bool:
	if not profile or profile.gather_per_second <= 0 or not is_instance_valid(ore) or ore.remaining <= 0:
		return false
	if order == Order.GATHER and deposit == ore and _mining_revision == grid_map.revision:
		return true
	var approach := ore.approach(grid_map, global_position)
	if approach == Vector3.INF:
		return false
	cancel_order()
	order = Order.GATHER
	deposit = ore
	_mining_revision = grid_map.revision
	move_to(approach)
	return true

func _physics_process(delta: float) -> void:
	if not is_alive():
		return
	_tick_stats(delta)
	_attack_timer = maxf(0.0, _attack_timer - delta)
	_scan_timer -= delta
	_slow_timer -= delta
	if _slow_timer <= 0:
		speed_multiplier = 1.0
	_update_block()
	if blocked_by:
		velocity = Vector3.ZERO
		if not _medic():
			_strike(blocked_by, delta)
		else:
			_support(delta, true)
		return
	if order == Order.GATHER:
		_gather(delta)
		return

	if profile and profile.effect == Effect.HEAL:
		_support(delta)
	elif order in [Order.ADVANCE, Order.FOCUS] or (order == Order.IDLE and (faction == &"enemy" or guard_when_idle)):
		_engage(delta)
	super._physics_process(delta)
	if not is_moving() and not _supporting and not _engaged and order in [Order.MOVE, Order.ADVANCE]:
		order = Order.IDLE

func _needs_approach(actor: RTSDamageable) -> bool:
	if flat_distance(actor.aim_point(global_position)) > attack_range:
		return true
	if attack_range >= 3 or airborne or not grid_map or not grid_map.terrain:
		return false
	var start := grid_map.world_to_cell(global_position)
	var goal := grid_map.world_to_cell(actor.global_position)
	return grid_map.high(start) != grid_map.high(goal) and not grid_map.can_step(start,goal)

func _engage(delta: float) -> void:
	var valid := is_instance_valid(target) and target.is_alive() and target.visible_to(faction) and can_hit(target)
	if order == Order.FOCUS and not valid:
		cancel_order()
		return
	if order != Order.FOCUS and (_scan_timer <= 0.0 or _engaged and not valid):
		_scan_timer = SCAN_TIME
		var previous := target
		target = _acquire_enemy()
		if target is RTSFacility and target != previous:
			stop()
		if _engaged and not target:
			if order == Order.ADVANCE:
				move_to(destination)
			else:
				stop()
		_engaged = target != null
	if not is_instance_valid(target) or not target.is_alive() or not target.visible_to(faction):
		_interrupt()
		return
	var aim := target.aim_point(global_position)
	if _needs_approach(target):
		_interrupt()
		if guard_when_idle and order == Order.IDLE:
			stop()
			return
		if target is RTSFacility and not target.mobile and not airborne:
			# An occupied center is unreachable. Approach the nearest accessible side.
			if not is_moving() or _path_revision != grid_map.revision:
				var goal: Vector3 = target.approach(global_position)
				if goal == Vector3.INF:
					cancel_order()
					return
				move_to(goal)
		else:
			if not move_to(target.global_position):
				cancel_order()
		return
	stop()
	_strike(target, delta)

func flat_distance(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()

func _medic() -> bool:
	return profile and profile.effect == Effect.HEAL

func can_hit(actor: RTSDamageable) -> bool:
	return not _medic() and (not actor.airborne or (profile and profile.can_attack_air))

func _interrupt() -> void:
	_preparing = null
	windup_left = 0.0

func _ready_to_fire(actor: RTSDamageable, delta: float) -> bool:
	var point := actor.aim_point(global_position)
	var aligned: bool
	if model is MainTank:
		aligned = model.aim(point,deg_to_rad(profile.turn_degrees)*delta,actor.airborne)
	else:
		aligned = _face(point,delta)
	if _attack_timer > 0 or not aligned:
		_interrupt()
		return false
	if actor != _preparing:
		_preparing = actor
		windup_left = profile.windup if profile else 0.0
	windup_left -= delta
	if windup_left > 0.00001:
		return false
	_interrupt()
	_follow_through = 1.0
	var interval := attack_interval * (0.5 if _active(Skill.RAPID_FIRE) else 1.0)
	_attack_timer = maxf(0.0, interval - (profile.windup if profile else 0.0))
	_peace_time = 0.0
	return true

func _strike(victim: RTSDamageable, delta: float) -> void:
	if not victim.visible_to(faction) or not can_hit(victim) or _needs_approach(victim):
		_interrupt()
		return
	if not _ready_to_fire(victim, delta):
		return
	var aim := victim.aim_point(global_position)
	var effect := profile.effect if profile else Effect.PHYSICAL
	var tint := Color("ff7059") if faction == &"enemy" else Color("ffe1a1")
	if effect == Effect.ARTS:
		tint = Color("ce90ff")
	if profile and profile.slow_fraction > 0 and victim is RTSCombatUnit:
		tint = profile.color
		victim.speed_multiplier = 0.25 if _active(Skill.SNARE) else 1.0 - profile.slow_fraction
		victim._slow_timer = profile.slow_seconds
	if victim.faction == faction:
		tint = Color("ff5948")
	if model is MainTank:
		if is_visible_in_tree() and visible_to(&"player"):
			model.fire()
			for muzzle in model.active_muzzles():
				action_effect.emit(muzzle.global_position, aim, tint)
	elif model is Pigeon:
		if is_visible_in_tree() and visible_to(&"player"):
			action_effect.emit(model.fire(aim),aim,tint)
	else:
		action_effect.emit(global_position, aim, tint)
	var power := attack_damage * (1.6 if _active(Skill.STRIKE) else 1.0)
	var penetration := profile.armor_penetration if profile else 0
	victim.take_damage(power, effect, penetration)
	if not profile or profile.splash_radius <= 0 or victim.faction == faction:
		return
	var blast := profile.splash_radius * (2.0 if _active(Skill.OVERLOAD) else 1.0)
	area_effect.emit(aim, blast, tint)
	for group in [&"combat_units", &"facilities"]:
		for other: RTSDamageable in get_tree().get_nodes_in_group(group):
			if other == victim or other.grid_map != grid_map or other.faction == faction or not other.is_alive():
				continue
			if other.airborne != victim.airborne or not can_hit(other):
				continue
			var hit := other.aim_point(aim)
			hit.y = aim.y
			if hit.distance_to(aim) <= blast:
				other.take_damage(power * 0.6, effect, penetration)

func _acquire_enemy() -> RTSDamageable:
	var best: RTSCombatUnit
	var best_score := INF
	var scan_range := attack_range if guard_when_idle and order == Order.IDLE else maxf(ALERT_RANGE, attack_range)
	for other: RTSCombatUnit in get_tree().get_nodes_in_group(&"combat_units"):
		if other.faction == faction or not other.is_alive() or other.grid_map != grid_map:
			continue
		var distance := flat_distance(other.global_position)
		if distance > scan_range or not can_hit(other) or not other.visible_to(faction):
			continue
		# Nearby defenders draw aggro even if another unit is slightly closer.
		if other.profile and distance <= other.profile.taunt_radius:
			distance -= 100.0
		if other == target:
			distance -= 0.5
		if distance < best_score:
			if grid_map and not airborne and _needs_approach(other):
				if grid_map.find_path(global_position, other.global_position).is_empty():
					continue
			best_score = distance
			best = other
	if best or order != Order.ADVANCE:
		return best
	# A ground advance can clear hostile production sites, never friendly ones.
	var building: RTSFacility
	for site: RTSFacility in get_tree().get_nodes_in_group(&"facilities"):
		if site.grid_map != grid_map or site.faction == faction or not site.is_alive() or not site.visible_to(faction):
			continue
		var distance := flat_distance(site.aim_point(global_position))
		if distance <= scan_range and distance < best_score:
			if not site.mobile and not airborne and distance > attack_range and site.approach(global_position) == Vector3.INF:
				continue
			best_score = distance
			building = site
	return building

func _support(delta: float, pinned := false) -> void:
	var patient: RTSCombatUnit
	var lowest := 1.0
	var fighting := false
	for ally: RTSCombatUnit in get_tree().get_nodes_in_group(&"combat_units"):
		if ally.faction != faction or not ally.is_alive() or ally.grid_map != grid_map:
			continue
		if flat_distance(ally.global_position) > attack_range:
			continue
		if ally != self and is_instance_valid(ally.target) and ally.target.is_alive() and (not ally.profile or ally.profile.effect != Effect.HEAL):
			if global_position.distance_to(ally.target.global_position) <= attack_range * 0.8:
				fighting = true
		var ratio := ally.health / ally.max_health
		if ratio < lowest:
			patient = ally
			lowest = ratio
	_turning_to_patient = patient != null
	if not patient:
		_interrupt()
	elif _ready_to_fire(patient, delta):
		patient._heal(attack_damage * (2.0 if _active(Skill.FIRST_AID) else 1.0))
		action_effect.emit(global_position, patient.global_position, profile.color)
	if pinned:
		return
	# A medic accompanies a focus order at support distance, never damaging enemies.
	if order == Order.FOCUS:
		if not is_instance_valid(target) or not target.is_alive() or not target.visible_to(faction):
			cancel_order()
		elif global_position.distance_to(target.global_position) > attack_range * 0.75:
			move_to(target.global_position)
		else:
			stop()
	elif order == Order.ADVANCE:
		_supporting = fighting
		if fighting:
			stop()
		elif not is_moving():
			move_to(destination)

func _gather(delta: float) -> void:
	if not is_instance_valid(deposit) or deposit.remaining <= 0:
		cancel_order()
		return
	var center := grid_map.cell_to_world(deposit.cell, terrain_offset)
	if flat_distance(center) > grid_map.cell_size + 0.15 or grid_map.high(grid_map.world_to_cell(global_position)) != grid_map.high(deposit.cell):
		if not is_moving():
			_mining_revision = -1
		if grid_map.revision != _mining_revision and not command_gather(deposit):
			cancel_order()
			gathering_failed.emit()
			return
		super._physics_process(delta)
		return
	stop()
	_face(center, delta)
	gather_progress += delta * (2.0 if _active(Skill.HARVEST) else 1.0)
	if gather_progress >= 1.0:
		gather_progress -= 1.0
		action_effect.emit(global_position, center, profile.color)
		deposit.extract(profile.gather_per_second, faction)
		if deposit.remaining == 0:
			cancel_order()

func _face(point: Vector3, delta: float) -> bool:
	var offset := point - global_position
	if offset.x * offset.x + offset.z * offset.z < 0.001:
		return true
	var yaw := atan2(-offset.x, -offset.z)
	var step := deg_to_rad(profile.turn_degrees if profile else 540) * delta
	rotation.y = rotate_toward(rotation.y, yaw, step)
	return absf(angle_difference(rotation.y, yaw)) < 0.12

func _steer(desired: Vector3, delta: float) -> Vector3:
	_progress_check -= delta
	if _progress_check <= 0 and not airborne:
		_progress_check = 0.32
		var point := _path[_path_index]
		var distance := flat_distance(point)
		if point == _last_waypoint and distance > _last_distance - 0.22:
			var obstacles: Array[Vector2i] = []
			for unit: RTSCombatUnit in get_tree().get_nodes_in_group(&"combat_units"):
				if unit != self and unit.grid_map == grid_map and not unit.airborne and unit.is_alive():
					obstacles.append(grid_map.world_to_cell(unit.global_position))
			var route := grid_map.detour(global_position, _destination_cell, obstacles)
			if not route.is_empty():
				route.append(_move_goal)
				_path = route
				_path_index = 0
				var offset := route[0] - global_position
				offset.y = 0
				desired = offset.normalized() * desired.length()
		_last_waypoint = point
		_last_distance = distance
	var steer := RTSUnitSpacing.steer(self, desired, delta)
	if not _preparing and not (_medic() and _attack_timer <= 0 and _turning_to_patient):
		var aligned := _face(global_position + steer, delta)
		if not aligned and profile and profile.chassis in [OperatorTemplate.Chassis.TANK, OperatorTemplate.Chassis.ASSAULT]:
			# A pivot is intentional. Avoid rerouting the vehicle back to a tile center.
			_last_distance = INF
			_progress_check = 0.32
			return Vector3.ZERO
	return steer

func radius() -> float:
	return profile.collision_radius if profile else 0.6

func block_limit() -> int:
	return profile.block_count + (2 if _active(Skill.FORTIFY) else 0) if profile else 0

func _update_block() -> void:
	holding = holding.filter(func(u): return is_instance_valid(u) and u.is_alive() and u.blocked_by == self)
	while holding.size() > block_limit():
		holding.pop_back().blocked_by = null
	if airborne:
		return
	if is_instance_valid(blocked_by):
		var incoming := _path[_path_index] - global_position if is_moving() else Vector3.ZERO
		incoming.y = 0.0
		var hold_range := minf(attack_range, radius() + blocked_by.radius() + 1.1)
		if blocked_by.is_alive() and not blocked_by._needs_approach(self) and blocked_by.visible_to(faction) and not blocked_by.is_moving() and flat_distance(blocked_by.global_position) <= hold_range:
			if incoming.dot(blocked_by.global_position - global_position) >= 0:
				return
		blocked_by.holding.erase(self)
		blocked_by = null
		_interrupt()
	if not is_moving():
		return
	var forward := _path[_path_index] - global_position
	forward.y = 0.0
	for other in RTSUnitSpacing.neighbors(self):
		if other.faction == faction or not other.visible_to(faction) or other.is_moving() or other.holding.size() >= other.block_limit():
			continue
		var reach := minf(attack_range, radius() + other.radius() + 0.85)
		if flat_distance(other.global_position) <= reach and forward.dot(other.global_position - global_position) > 0:
			blocked_by = other
			other.holding.append(self)
			return

func _active(kind: Skill) -> bool:
	return skill_left > 0 and profile and profile.skill == kind

func skill_ready() -> bool:
	return is_alive() and profile and profile.skill != Skill.NONE and skill_left <= 0 and sp >= profile.sp_cost

func activate_skill() -> bool:
	if not skill_ready():
		return false
	sp = 0
	skill_left = profile.skill_seconds
	area_effect.emit(global_position, 1.6, profile.color)
	return true

func _heal(amount: float) -> void:
	if is_alive() and health < max_health and amount > 0:
		health = minf(max_health, health + amount)
		health_changed.emit(self)

func _tick_stats(delta: float) -> void:
	if not profile:
		return
	_peace_time += delta
	if _peace_time >= REGEN_DELAY:
		_heal(profile.regen_per_second * delta)
	if skill_left > 0:
		skill_left = maxf(0, skill_left - delta)
	elif profile.skill != Skill.NONE:
		sp = minf(profile.sp_cost, sp + delta * profile.sp_per_second)

func set_selected(value: bool) -> void:
	if is_instance_valid(_selection_marker):
		_selection_marker.visible = value

func take_damage(amount: float, effect := Effect.PHYSICAL, penetration := 0) -> void:
	if not is_alive() or amount <= 0:
		return
	if profile and effect != Effect.TRUE_DAMAGE:
		if effect == Effect.ARTS:
			amount *= 1.0 - profile.resistance / 100.0
		else:
			var armor := profile.defense + (15 if _active(Skill.FORTIFY) else 0)
			amount = maxf(amount * 0.05, amount - maxi(0, armor - penetration))
	_peace_time = 0.0
	super.take_damage(amount, effect)
