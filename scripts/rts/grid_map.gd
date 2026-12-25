class_name RTSGridMap
extends Node3D

## Grid based world data shared by units, buildings, and map tools.

@export var grid_size: Vector2i = Vector2i(64, 64)
@export var cell_size: float = 2.0
@export var map_origin: Vector3 = Vector3.ZERO

@export_range(1, 200) var player_limit := 24
@export_range(1, 200) var enemy_limit := 14

var _walkable: PackedByteArray
var _occupied: PackedByteArray
var _astar := AStarGrid2D.new()
# Elevation restricts individual edges, not whole tiles.
var _routes := AStar2D.new()
var _route_revision := -1
var _path_cache: Dictionary = {}
var vision: RTSVision
var terrain: RTSTerrain
var revision := 0

func population_limit(team: StringName) -> int:
	return player_limit if team == &"player" else enemy_limit

func population(team: StringName) -> int:
	var total := 0
	for unit: RTSCombatUnit in get_tree().get_nodes_in_group(&"combat_units"):
		if unit.grid_map == self and unit.is_alive() and unit.faction == team and unit.profile:
			total += unit.profile.population
	for site: RTSFacility in get_tree().get_nodes_in_group(&"facilities"):
		if site.grid_map == self and site.is_alive() and site.faction == team:
			for product in site.jobs:
				total += product.population
	return total

func _ready() -> void:
	_rebuild_storage()

func configure(dimensions: Vector2i, highlands: Dictionary = {}, ramps: Dictionary = {}) -> void:
	grid_size = dimensions
	map_origin = Vector3(-dimensions.x, 0, -dimensions.y) * cell_size * 0.5
	terrain = RTSTerrain.new(grid_size,cell_size,map_origin,highlands,ramps) if not highlands.is_empty() else null
	_rebuild_storage()

func high(cell: Vector2i) -> bool:
	return terrain != null and terrain.highlands.has(cell)

func can_step(a: Vector2i, b: Vector2i) -> bool:
	if not is_walkable(b) or is_occupied(b):
		return false
	if a == b:
		return true
	var dir := (b-a).abs()
	if dir.x > 1 or dir.y > 1:
		return false
	if dir.x == 0 or dir.y == 0:
		return not terrain or RTSLevel.connected(terrain.highlands,terrain.ramps,a,b)
	# Only take a diagonal entirely on one terrace. Cross a ramp head-on.
	var p := Vector2i(a.x,b.y)
	var q := Vector2i(b.x,a.y)
	return is_walkable(p) and is_walkable(q) and not is_occupied(p) and not is_occupied(q) \
		and high(a) == high(b) and high(a) == high(p) and high(a) == high(q)

func _ensure_routes() -> void:
	if _route_revision == revision:
		return
	_routes.clear()
	_routes.reserve_space(grid_size.x*grid_size.y)
	for y in grid_size.y:
		for x in grid_size.x:
			var cell := Vector2i(x,y)
			if not is_walkable(cell) or is_occupied(cell):
				continue
			var id := _index(cell)
			_routes.add_point(id,Vector2(cell))
			for offset: Vector2i in [Vector2i.LEFT,Vector2i.UP,Vector2i(-1,-1),Vector2i(1,-1)]:
				var next := cell+offset
				if can_step(cell,next):
					_routes.connect_points(id,_index(next))
	_route_revision = revision

func _route(start: Vector2i, goal: Vector2i) -> PackedVector2Array:
	if not terrain:
		return _astar.get_point_path(start,goal)
	_ensure_routes()
	if not _routes.has_point(_index(start)) or not _routes.has_point(_index(goal)):
		return PackedVector2Array()
	return _routes.get_point_path(_index(start),_index(goal))

func elevation(point: Vector3) -> float:
	return terrain.height_at(point) if terrain else map_origin.y

func _rebuild_storage() -> void:
	var count := grid_size.x * grid_size.y
	_walkable.resize(count)
	_occupied.resize(count)
	_walkable.fill(1)
	_occupied.fill(0)
	_astar.region = Rect2i(Vector2i.ZERO, grid_size)
	_astar.cell_size = Vector2.ONE
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	_path_cache.clear()
	revision += 1

func is_inside(cell: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, grid_size).has_point(cell)

func world_to_cell(world_position: Vector3) -> Vector2i:
	var local := world_position - map_origin
	return Vector2i(floor(local.x / cell_size), floor(local.z / cell_size))

func cell_to_world(cell: Vector2i, height: float = 0.0) -> Vector3:
	if high(cell):
		height += RTSTerrain.RISE
	return map_origin + Vector3((cell.x + 0.5) * cell_size, height, (cell.y + 0.5) * cell_size)

func set_walkable(cell: Vector2i, value: bool) -> void:
	if not is_inside(cell):
		return
	_walkable[_index(cell)] = 1 if value else 0
	_astar.set_point_solid(cell, not value or is_occupied(cell))
	_path_cache.clear()
	revision += 1

func is_walkable(cell: Vector2i) -> bool:
	return is_inside(cell) and _walkable[_index(cell)] == 1

func is_occupied(cell: Vector2i) -> bool:
	return is_inside(cell) and _occupied[_index(cell)] == 1

func can_place(footprint: Vector2i, anchor: Vector2i) -> bool:
	for x in range(footprint.x):
		for y in range(footprint.y):
			var cell := anchor + Vector2i(x, y)
			if not is_walkable(cell) or is_occupied(cell) or high(cell) != high(anchor):
				return false
	return true

func set_occupied(footprint: Vector2i, anchor: Vector2i, value: bool) -> bool:
	if value and not can_place(footprint, anchor):
		return false
	for x in range(footprint.x):
		for y in range(footprint.y):
			var cell := anchor + Vector2i(x, y)
			if is_inside(cell):
				_occupied[_index(cell)] = 1 if value else 0
				_astar.set_point_solid(cell, value or not is_walkable(cell))
	_path_cache.clear()
	revision += 1
	return true

func find_path(start_world: Vector3, goal_world: Vector3) -> PackedVector3Array:
	var start := world_to_cell(start_world)
	var goal := world_to_cell(goal_world)
	start = nearest_walkable(start)
	goal = nearest_walkable(goal)
	if not is_inside(start) or not is_inside(goal):
		return PackedVector3Array()
	var key := "%d,%d>%d,%d" % [start.x, start.y, goal.x, goal.y]
	var points: PackedVector2Array
	if _path_cache.has(key):
		points = _path_cache[key]
	else:
		points = _simplify_path(_route(start,goal))
		_path_cache[key] = points
	var path := PackedVector3Array()
	for point in points:
		path.append(cell_to_world(Vector2i(point), start_world.y - elevation(start_world)))
	return path

func nearest_walkable(cell: Vector2i) -> Vector2i:
	if is_inside(cell) and is_walkable(cell) and not is_occupied(cell):
		return cell
	for radius in range(1, 8):
		for x in range(-radius, radius + 1):
			for y in range(-radius, radius + 1):
				if abs(x) != radius and abs(y) != radius:
					continue
				var candidate := cell + Vector2i(x, y)
				if is_inside(candidate) and is_walkable(candidate) and not is_occupied(candidate):
					return candidate
	return Vector2i(-999999, -999999)

func _simplify_path(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() <= 2:
		return points
	var result := PackedVector2Array([points[0]])
	for index in range(1, points.size() - 1):
		var previous := Vector2i(points[index - 1])
		var current := Vector2i(points[index])
		var next := Vector2i(points[index + 1])
		var first_direction := Vector2i(int(sign(current.x - previous.x)), int(sign(current.y - previous.y)))
		var second_direction := Vector2i(int(sign(next.x - current.x)), int(sign(next.y - current.y)))
		if first_direction != second_direction or high(previous) != high(current) or high(current) != high(next):
			result.append(points[index])
	result.append(points[points.size() - 1])
	return result

func _index(cell: Vector2i) -> int:
	return cell.y * grid_size.x + cell.x


## Temporary avoidance must not invalidate other routes or end up in the shared cache.
func detour(start_world: Vector3, goal: Vector2i, obstacles: Array[Vector2i]) -> PackedVector3Array:
	var start := world_to_cell(start_world)
	var route := PackedVector3Array()
	if not is_inside(start) or not is_inside(goal):
		return route
	if terrain:
		_ensure_routes()
	var marked: Array[Vector2i] = []
	for cell in obstacles:
		if cell != start and cell != goal and is_walkable(cell) and not is_occupied(cell):
			if terrain:
				_routes.set_point_disabled(_index(cell),true)
			else:
				_astar.set_point_solid(cell,true)
			marked.append(cell)
	var points := _route(start,goal)
	for cell in marked:
		if terrain:
			_routes.set_point_disabled(_index(cell),false)
		else:
			_astar.set_point_solid(cell,false)
	for point in _simplify_path(points):
		if Vector2i(point) != start:
			route.append(cell_to_world(Vector2i(point), start_world.y - elevation(start_world)))
	return route

## Trace crossed cell edges, including exact corner hits. Never smooth across a ramp.
func _flat_line(a: Vector3, b: Vector3) -> bool:
	var cell := world_to_cell(a)
	var end := world_to_cell(b)
	if not can_step(cell,cell) or high(cell) != high(end):
		return false
	var ray := Vector2(b.x-a.x,b.z-a.z)
	var step := Vector2i(ray.sign())
	var boundary := cell_to_world(cell) - a
	var tx := (boundary.x + step.x * cell_size * 0.5) / ray.x if step.x else INF
	var tz := (boundary.z + step.y * cell_size * 0.5) / ray.y if step.y else INF
	var dx := cell_size / absf(ray.x) if step.x else INF
	var dz := cell_size / absf(ray.y) if step.y else INF
	while cell != end:
		var next := cell
		if cell.x != end.x and (cell.y == end.y or tx <= tz + 0.000001):
			next.x += step.x
		if cell.y != end.y and (cell.x == end.x or tz <= tx + 0.000001):
			next.y += step.y
		if high(cell) != high(next) or not can_step(cell,next):
			return false
		if next.x != cell.x:
			tx += dx
		if next.y != cell.y:
			tz += dz
		cell = next
	return true

func clear_line(a: Vector3, b: Vector3, radius: float) -> bool:
	if not _flat_line(a,b):
		return false
	if radius <= 0:
		return true
	var side := Vector3(a.z-b.z,0,b.x-a.x).normalized() * radius
	return _flat_line(a+side,b+side) and _flat_line(a-side,b-side)

## Preserve arbitrary clicks, sliding a footprint away from solid edges if needed.
func standing_point(point: Vector3, radius: float) -> Vector3:
	var cell := world_to_cell(point)
	if not can_step(cell,cell):
		return Vector3.INF
	var center := cell_to_world(cell)
	var limit := maxf(0.0,cell_size * 0.5 - radius)
	var x := int(signf(point.x-center.x))
	var z := int(signf(point.z-center.z))
	if absf(point.x-center.x) > limit and not can_step(cell,cell+Vector2i(x,0)):
		point.x = center.x + x * limit
	if absf(point.z-center.z) > limit and not can_step(cell,cell+Vector2i(0,z)):
		point.z = center.z + z * limit
	if absf(point.x-center.x) > limit and absf(point.z-center.z) > limit and not can_step(cell,cell+Vector2i(x,z)):
		if absf(point.x-center.x) < absf(point.z-center.z):
			point.x = center.x + x * limit
		else:
			point.z = center.z + z * limit
	point.y = elevation(point)
	return point

## A* supplies the corridor. Only keep waypoints needed for corners and height changes.
func travel_path(start: Vector3, goal: Vector3, radius: float) -> PackedVector3Array:
	if clear_line(start,goal,radius):
		return PackedVector3Array([goal])
	var corridor := find_path(start,goal)
	var result := PackedVector3Array()
	if corridor.is_empty():
		return result
	if world_to_cell(corridor[-1]) == world_to_cell(goal):
		corridor.append(goal)
	var from := start
	var i := 0
	while i < corridor.size():
		var last := i
		while last+1 < corridor.size() and clear_line(from,corridor[last+1],radius):
			last += 1
		from = corridor[last]
		result.append(from)
		i = last + 1
	return result
