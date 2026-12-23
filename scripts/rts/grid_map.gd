class_name RTSGridMap
extends Node3D

## Grid based world data shared by units, buildings, and map tools.

@export var grid_size: Vector2i = Vector2i(64, 64)
@export var cell_size: float = 2.0
@export var map_origin: Vector3 = Vector3.ZERO

var _walkable: PackedByteArray
var _occupied: PackedByteArray
var _astar := AStarGrid2D.new()
var _path_cache: Dictionary = {}

func _ready() -> void:
	_rebuild_storage()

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

func is_inside(cell: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, grid_size).has_point(cell)

func world_to_cell(world_position: Vector3) -> Vector2i:
	var local := world_position - map_origin
	return Vector2i(floor(local.x / cell_size), floor(local.z / cell_size))

func cell_to_world(cell: Vector2i, height: float = 0.0) -> Vector3:
	return map_origin + Vector3((cell.x + 0.5) * cell_size, height, (cell.y + 0.5) * cell_size)

func set_walkable(cell: Vector2i, value: bool) -> void:
	if not is_inside(cell):
		return
	_walkable[_index(cell)] = 1 if value else 0
	_astar.set_point_solid(cell, not value or is_occupied(cell))
	_path_cache.clear()

func is_walkable(cell: Vector2i) -> bool:
	return is_inside(cell) and _walkable[_index(cell)] == 1

func is_occupied(cell: Vector2i) -> bool:
	return is_inside(cell) and _occupied[_index(cell)] == 1

func can_place(footprint: Vector2i, anchor: Vector2i) -> bool:
	for x in range(footprint.x):
		for y in range(footprint.y):
			var cell := anchor + Vector2i(x, y)
			if not is_walkable(cell) or is_occupied(cell):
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
	return true

func find_path(start_world: Vector3, goal_world: Vector3) -> PackedVector3Array:
	var start := world_to_cell(start_world)
	var goal := world_to_cell(goal_world)
	start = _nearest_walkable(start)
	goal = _nearest_walkable(goal)
	if not is_inside(start) or not is_inside(goal):
		return PackedVector3Array()
	var key := "%d,%d>%d,%d" % [start.x, start.y, goal.x, goal.y]
	var points: PackedVector2Array
	if _path_cache.has(key):
		points = _path_cache[key]
	else:
		points = _simplify_path(_astar.get_point_path(start, goal))
		_path_cache[key] = points
	var path := PackedVector3Array()
	for point in points:
		path.append(cell_to_world(Vector2i(point), start_world.y))
	return path

func _nearest_walkable(cell: Vector2i) -> Vector2i:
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
		if first_direction != second_direction:
			result.append(points[index])
	result.append(points[points.size() - 1])
	return result

func _index(cell: Vector2i) -> int:
	return cell.y * grid_size.x + cell.x

