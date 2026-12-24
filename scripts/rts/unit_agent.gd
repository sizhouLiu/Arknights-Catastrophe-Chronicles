class_name RTSUnitAgent
extends CharacterBody3D

## Lightweight unit movement component using the shared grid path.

@export var move_speed: float = 5.0
@export var waypoint_tolerance: float = 0.12
@export var grid_map_path: NodePath

var grid_map: RTSGridMap
var _path := PackedVector3Array()
var _path_index := 0
var _path_revision := -1
var speed_multiplier := 1.0
var airborne := false
var terrain_offset := 0.0
var _destination_cell := Vector2i(999999, 999999)

func _ready() -> void:
	if grid_map == null and not grid_map_path.is_empty():
		grid_map = get_node_or_null(grid_map_path) as RTSGridMap

func move_to(world_position: Vector3) -> bool:
	if not grid_map:
		return false
	var destination_cell := grid_map.world_to_cell(world_position)
	if destination_cell == _destination_cell and is_moving() and _path_revision == grid_map.revision:
		return true
	var route: PackedVector3Array
	if airborne and grid_map.is_inside(destination_cell):
		route = PackedVector3Array([grid_map.cell_to_world(destination_cell)])
	else:
		route = grid_map.find_path(global_position, world_position)
	if route.is_empty():
		return false
	_path_revision = grid_map.revision
	_destination_cell = destination_cell
	_path = route
	# A* includes the start cell. On a mid-step replan its center may be behind us.
	# Keep the only point of a same-cell route, or a corrected start outside our cell.
	_path_index = 0
	if route.size() > 1 and grid_map.world_to_cell(route[0]) == grid_map.world_to_cell(global_position):
		_path_index = 1
	return true

func stop() -> void:
	_path = PackedVector3Array()
	_path_index = 0
	_destination_cell = Vector2i(999999, 999999)
	velocity = Vector3.ZERO

func is_moving() -> bool:
	return _path_index < _path.size()

func _physics_process(delta: float) -> void:
	if is_moving() and _path_revision != grid_map.revision:
		if not move_to(grid_map.cell_to_world(_destination_cell)):
			stop()
	# Consume reached waypoints without inserting idle frames at corners.
	while is_moving():
		var offset := _path[_path_index] - global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance <= waypoint_tolerance:
			_path_index += 1
			continue
		velocity = _steer(offset.normalized() * minf(move_speed * speed_multiplier, distance / delta), delta)
		if grid_map.terrain and not airborne:
			var current := grid_map.world_to_cell(global_position)
			var next := grid_map.world_to_cell(global_position + velocity * delta)
			if not grid_map.can_step(current,next):
				# A newly assigned path may start off-center next to a cliff.
				var correction := grid_map.cell_to_world(current) - global_position
				correction.y = 0
				velocity = correction.limit_length(move_speed * speed_multiplier * delta) / delta
		move_and_slide()
		follow_ground()
		return
	velocity = Vector3.ZERO

func _steer(desired: Vector3, _delta: float) -> Vector3:
	return desired

func follow_ground() -> void:
	if grid_map and grid_map.terrain and not airborne:
		global_position.y = terrain_offset + grid_map.elevation(global_position)
