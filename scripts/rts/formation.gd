class_name RTSFormation
extends RefCounted

## Air and ground squads can occupy the same space. Solve the two layers separately.
static func arrange(units: Array[RTSCombatUnit], center: Vector3, allies: Array[RTSCombatUnit]) -> Dictionary:
	var result := {}
	for flying in [false,true]:
		var members := units.filter(func(u): return u.airborne == flying)
		if members.is_empty():
			continue
		var reserved := allies.filter(func(u): return u.airborne == flying and u not in members and not u.is_moving())
		_arrange_layer(members,center,reserved,result)
	return result

static func _free(grid: RTSGridMap, point: Vector3, radius: float, air: bool, reserved: Array) -> bool:
	if not grid.is_inside(grid.world_to_cell(point)):
		return false
	if not air:
		var safe := grid.standing_point(point,radius)
		if not safe.is_finite() or absf(safe.x-point.x) > 0.001 or absf(safe.z-point.z) > 0.001:
			return false
	for ally: RTSCombatUnit in reserved:
		if ally.flat_distance(point) < radius + ally.radius() + 0.04:
			return false
	return true

static func _arrange_layer(members: Array[RTSCombatUnit], center: Vector3, reserved: Array, result: Dictionary) -> void:
	var grid := members[0].grid_map
	var air := members[0].airborne
	var centroid := Vector3.ZERO
	var radius := 0.0
	for unit in members:
		centroid += unit.global_position
		radius = maxf(radius,unit.radius())
	centroid /= members.size()
	# Translate an already compact squad on small nudges. Keep individual offsets.
	var shift := center-centroid
	shift.y = 0
	var spacing := radius*2.0+0.12
	var compact := shift.length() <= 5.0 and members.size() > 1
	for unit in members:
		if not compact:
			break
		var translated := unit.global_position + shift
		compact = unit.flat_distance(centroid) < spacing*sqrt(members.size())*0.75 \
			and _free(grid,translated,unit.radius(),air,reserved) \
			and (air or grid.clear_line(center,translated,0.0))
	if compact:
		for unit in members:
			var point := unit.global_position+shift
			point.y = grid.elevation(point)
			result[unit] = point
		return

	var origin := center
	if not air:
		var safe := grid.standing_point(center,radius)
		if safe.is_finite():
			origin = safe
	var slots: Array[Vector3] = []
	# Concentric staggered rings. A full first ring fits the initial seven operators.
	var small := members.size() in [2,3,4,5,6]
	var on_ground := grid.can_step(grid.world_to_cell(origin),grid.world_to_cell(origin))
	for ring in range(1 if small else 0,9):
		var count := maxi(1,ring*6)
		var distance := spacing * ring
		if small and ring == 1:
			count = members.size()
			distance = spacing / (2.0*sin(PI/count))
		elif ring > 1:
			count = mini(count,maxi(2,members.size()-slots.size()))
		for i in count:
			var angle := TAU*(i + 0.5*(ring%2))/count
			var slot := origin + Vector3(cos(angle),0,sin(angle))*distance
			if not _free(grid,slot,radius,air,reserved):
				continue
			if not air and on_ground and not grid.clear_line(origin,slot,0.0):
				continue
			slot.y = grid.elevation(slot)
			slots.append(slot)
			if slots.size() == members.size():
				break
		if slots.size() == members.size():
			break
	# Swap crossed assignments whenever doing so lowers total squared travel.
	for pass_index in slots.size():
		var changed := false
		for i in slots.size():
			for j in i:
				var delta := members[i].global_position-members[j].global_position
				delta.y = 0
				if delta.dot(slots[i]-slots[j]) < -0.001:
					var tmp := slots[i]
					slots[i] = slots[j]
					slots[j] = tmp
					changed = true
		if not changed:
			break
	for i in slots.size():
		result[members[i]] = slots[i]
