class_name RTSFacility
extends RTSDamageable

## The command vehicle and its deployed HQ are one selectable entity.
const LIMIT := 5
var definition: RTSBuildingDefinition
var mobile := false
var anchor: Vector2i
var rally_point := Vector3.INF
var rally: Vector2i:
	get:
		return grid_map.world_to_cell(rally_point) if rally_point.is_finite() else Vector2i(-1,-1)
var jobs: Array[OperatorTemplate] = []
var elapsed := 0.0
var model: Node3D
var level := 1

func _ready() -> void:
	add_to_group(&"facilities")
	max_health = definition.max_health
	super._ready()

func _process(delta: float) -> void:
	if model and model.has_method("set_deployed"):
		model.moving = mobile and is_moving()
	if mobile and model and is_moving() and velocity.length_squared() > .01:
		var heading := atan2(velocity.z,-velocity.x)
		model.rotation.y = rotate_toward(model.rotation.y,heading,delta*2.8)

func aim_point(from: Vector3) -> Vector3:
	var center := global_position + Vector3.UP
	if mobile:
		return center
	var half_size := Vector2(definition.footprint) * grid_map.cell_size * 0.5
	return center + Vector3(clampf(from.x - center.x, -half_size.x, half_size.x), 0,
		clampf(from.z - center.z, -half_size.y, half_size.y))

func approach(start: Vector3) -> Vector3:
	var best := Vector3.INF
	var shortest := INF
	for cell in _perimeter():
		if not grid_map.is_walkable(cell) or grid_map.is_occupied(cell):
			continue
		var goal := grid_map.cell_to_world(cell)
		var path := grid_map.find_path(start, goal)
		if path.is_empty():
			continue
		var cost := start.distance_to(path[0])
		for i in range(1, path.size()):
			cost += path[i - 1].distance_to(path[i])
		if cost < shortest:
			best = goal
			shortest = cost
	return best

func title() -> String:
	return "基地车" if mobile else definition.display_name

func footprint() -> Rect2i:
	return Rect2i(anchor, definition.footprint)

static func can_build(grid_map: RTSGridMap, cell: Vector2i, blueprint: RTSBuildingDefinition) -> bool:
	if not grid_map.can_place(blueprint.footprint, cell):
		return false
	var area := Rect2i(cell, blueprint.footprint)
	if grid_map.vision:
		for x in range(cell.x, area.end.x):
			for y in range(cell.y, area.end.y):
				if not grid_map.vision.sees(&"player", grid_map.cell_to_world(Vector2i(x,y))):
					return false
	for unit: RTSCombatUnit in grid_map.get_tree().get_nodes_in_group(&"combat_units"):
		if unit.grid_map == grid_map and not unit.airborne and area.has_point(grid_map.world_to_cell(unit.global_position)):
			return false
	return true

func deploy(cell: Vector2i) -> bool:
	if not grid_map.set_occupied(definition.footprint, cell, true):
		return false
	stop()
	mobile = false
	anchor = cell
	var size := definition.footprint
	position = (grid_map.cell_to_world(cell) + grid_map.cell_to_world(cell + size - Vector2i.ONE)) * 0.5
	refresh_model()
	return true

func pack() -> void:
	if definition.building_id != &"hq" or mobile:
		return
	grid_map.set_occupied(definition.footprint, anchor, false)
	mobile = true
	refresh_model()

func refresh_model() -> void:
	if model and model.has_method("set_deployed") and definition.building_id == &"hq":
		model.set_deployed(not mobile)
		return
	if model:
		model.queue_free()
	model = IndustrialModels.new()
	add_child(model)
	if definition.building_id == &"hq":
		model.queue_free()
		model = preload("res://scripts/art/kestrel_hq.gd").new()
		add_child(model)
		model.setup(not mobile)
	else:
		model.structure(definition, faction == &"enemy")
		model.scale = Vector3(0.45, 0.15, 0.45)
		model.create_tween().tween_property(model, "scale", Vector3.ONE, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func enqueue(product: OperatorTemplate) -> bool:
	if grid_map.population(faction) + product.population > grid_map.population_limit(faction):
		return false
	if jobs.size() >= LIMIT or product not in definition.products:
		return false
	jobs.append(product)
	return true

func cancel_last() -> int:
	if jobs.is_empty():
		return 0
	var product: OperatorTemplate = jobs.pop_back()
	if jobs.is_empty():
		elapsed = 0
	return product.cost

func progress() -> float:
	return 0.0 if jobs.is_empty() else elapsed / jobs[0].production_seconds

func advance(delta: float) -> bool:
	if jobs.is_empty():
		return false
	elapsed = minf(elapsed + delta, jobs[0].production_seconds)
	return progress() >= 1.0

func finish_job() -> OperatorTemplate:
	elapsed = 0.0
	return jobs.pop_front()

func upgrade() -> bool:
	if level >= definition.max_level:
		return false
	level += 1
	max_health = definition.max_health + (level - 1) * 100
	health = minf(health + 100.0, max_health)
	if model:
		var tween := model.create_tween()
		tween.tween_property(model, "scale", model.scale * 1.04, 0.24)
		tween.tween_property(model, "scale", model.scale, 0.24)
	return true

func _perimeter() -> Array[Vector2i]:
	var area := footprint()
	var candidates: Array[Vector2i] = []
	for x in range(area.position.x, area.end.x):
		candidates.append(Vector2i(x, area.end.y))
		candidates.append(Vector2i(x, area.position.y - 1))
	for y in range(area.position.y, area.end.y):
		candidates.append(Vector2i(area.end.x, y))
		candidates.append(Vector2i(area.position.x - 1, y))
	return candidates.filter(func(cell): return grid_map.high(cell) == grid_map.high(anchor))

## Hold finished jobs if all adjacent exits are blocked.
func exit_cell(taken: Dictionary) -> Vector2i:
	var best := Vector2i(-1, -1)
	var score := INF
	for cell in _perimeter():
		if taken.has(cell) or not grid_map.is_walkable(cell) or grid_map.is_occupied(cell):
			continue
		if not grid_map.is_inside(rally):
			return cell
		if cell.distance_squared_to(rally) < score:
			score = cell.distance_squared_to(rally)
			best = cell
	return best
