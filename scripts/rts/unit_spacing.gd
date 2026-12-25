class_name RTSUnitSpacing
extends Node

## Resolve small residual overlaps after both sides move. Never push through terrain.
var grid: RTSGridMap

func _ready() -> void:
	process_physics_priority = 10

static func clear_at(unit: RTSCombatUnit, point: Vector3) -> bool:
	var cell := unit.grid_map.world_to_cell(point)
	if unit.airborne:
		return unit.grid_map.is_inside(cell)
	if unit.grid_map.terrain:
		return unit.grid_map.can_step(unit.grid_map.world_to_cell(unit.global_position),cell)
	return unit.grid_map.is_walkable(cell) and not unit.grid_map.is_occupied(cell)

static func neighbors(unit: RTSCombatUnit) -> Array[RTSCombatUnit]:
	var nearby: Array[RTSCombatUnit] = []
	for other: RTSCombatUnit in unit.get_tree().get_nodes_in_group(&"combat_units"):
		if other == unit or other.grid_map != unit.grid_map or other.airborne != unit.airborne or not other.is_alive():
			continue
		if unit.flat_distance(other.global_position) < 3.0:
			if unit.grid_map.terrain and not unit.airborne:
				var a := unit.grid_map.world_to_cell(unit.global_position)
				var b := unit.grid_map.world_to_cell(other.global_position)
				if unit.grid_map.high(a) != unit.grid_map.high(b) and not unit.grid_map.can_step(a,b):
					continue
			nearby.append(other)
	return nearby

static func steer(unit: RTSCombatUnit, desired: Vector3, delta: float) -> Vector3:
	var speed := desired.length()
	var forward := desired.normalized()
	var side := Vector3(-forward.z, 0, forward.x)
	var nearest := INF
	var turn := 0.0
	for other in neighbors(unit):
		var gap := other.global_position - unit.global_position
		gap.y = 0
		var ahead := gap.dot(forward)
		var width := unit.radius() + other.radius()
		if ahead <= 0 or ahead >= nearest or ahead > width + 0.65 or absf(gap.dot(side)) >= width:
			continue
		if gap.length() > unit.flat_distance(unit._path[unit._path_index]) + 0.15:
			continue
		if other.is_moving() and other.velocity.dot(forward) >= speed * 0.95:
			continue
		nearest = ahead
		turn = -1.0 if gap.dot(side) > 0.001 else 1.0
	if turn:
		var step := (forward * 0.35 + side * turn).normalized() * speed
		if clear_at(unit, unit.global_position + step * delta):
			return step
		if clear_at(unit, unit.global_position - side * turn * speed * delta):
			return -side * turn * speed
	if clear_at(unit, unit.global_position + desired * delta):
		return desired
	for slide in [Vector3(desired.x,0,0), Vector3(0,0,desired.z)]:
		if slide.length_squared() > 0.00001 and clear_at(unit, unit.global_position + slide * delta):
			return slide
	return Vector3.ZERO

func _physics_process(delta: float) -> void:
	var units: Array[RTSCombatUnit] = []
	for unit: RTSCombatUnit in get_tree().get_nodes_in_group(&"combat_units"):
		if unit.grid_map == grid and unit.is_alive():
			units.append(unit)
	for i in units.size():
		var a := units[i]
		for j in range(i):
			var b := units[j]
			if a.airborne != b.airborne:
				continue
			var diff := a.global_position - b.global_position
			diff.y = 0
			var overlap := a.radius() + b.radius() - diff.length()
			if overlap <= 0.0001:
				continue
			if grid.terrain and not a.airborne and not grid.can_step(grid.world_to_cell(a.global_position),grid.world_to_cell(b.global_position)):
				continue
			var push := (diff.normalized() if diff.length_squared() > 0.000001 else Vector3.RIGHT) * overlap
			var share := 0.5 if a.is_moving() == b.is_moving() else (1.0 if a.is_moving() else 0.0)
			if a.faction == b.faction and not a.blocked_by and not b.blocked_by and a.holding.is_empty() and b.holding.is_empty():
				share = clampf(share, 0.35, 0.65)
			if not clear_at(a, a.global_position + push * share):
				share = 0.0
			if not clear_at(b, b.global_position - push * (1.0 - share)):
				share = 1.0
			if clear_at(a, a.global_position + push * share):
				a.global_position += push * share
				b.global_position -= push * (1.0 - share)

	# An ally may have yielded to a straggler entering the middle of the squad.
	# Ease back to the assigned spot only when the next step is unobstructed.
	for unit in units:
		if unit.order != RTSCombatUnit.Order.IDLE or unit.is_moving() or unit._path.is_empty() or unit.blocked_by or not unit.holding.is_empty():
			continue
		var gap := unit._move_goal - unit.global_position
		gap.y = 0
		if gap.length_squared() < 0.000025 or gap.length_squared() > 2.25:
			continue
		var point := unit.global_position + gap.limit_length(unit.move_speed * 0.5 * delta)
		if clear_at(unit,point) and not neighbors(unit).any(func(u): return u.flat_distance(point) < u.radius()+unit.radius()):
			unit.global_position = point
	if grid.terrain:
		for unit in units:
			unit.follow_ground()
