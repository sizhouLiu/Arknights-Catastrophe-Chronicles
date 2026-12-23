class_name RTSUnitAgent
extends CharacterBody3D

## Lightweight unit movement component using the shared grid path.

@export var move_speed: float = 5.0
@export var waypoint_tolerance: float = 0.12
@export var grid_map_path: NodePath

var grid_map: RTSGridMap
var _path := PackedVector3Array()
var _path_index := 0

func _ready() -> void:
	if grid_map == null and not grid_map_path.is_empty():
		grid_map = get_node_or_null(grid_map_path) as RTSGridMap

func move_to(world_position: Vector3) -> void:
	if not grid_map:
		return
	_path = grid_map.find_path(global_position, world_position)
	_path_index = 0

func stop() -> void:
	_path = PackedVector3Array()
	_path_index = 0
	velocity = Vector3.ZERO

func _physics_process(delta: float) -> void:
	if _path_index >= _path.size():
		velocity = Vector3.ZERO
		return
	var target := _path[_path_index]
	target.y = global_position.y
	var offset := target - global_position
	if offset.length() <= waypoint_tolerance:
		_path_index += 1
		return
	velocity = offset.normalized() * move_speed
	move_and_slide()

