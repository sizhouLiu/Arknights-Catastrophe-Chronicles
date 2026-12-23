class_name RTSBuildingPlacement
extends Node3D

## Preview and commit building placement against RTSGridMap.

signal placement_changed(valid: bool, cell: Vector2i)
signal building_placed(building: Node3D, cell: Vector2i)

@export var grid_map_path: NodePath
@export var preview_height: float = 0.05

var grid_map: RTSGridMap
var active_definition: RTSBuildingDefinition
var preview: Node3D
var preview_cell := Vector2i(-1, -1)
var preview_valid := false

func _ready() -> void:
	grid_map = get_node_or_null(grid_map_path) as RTSGridMap

func begin(definition: RTSBuildingDefinition) -> void:
	cancel()
	active_definition = definition
	preview = definition.scene.instantiate() if definition.scene else _make_placeholder(definition.footprint)
	add_child(preview)

func update_cursor(world_position: Vector3) -> void:
	if not active_definition or not grid_map:
		return
	preview_cell = grid_map.world_to_cell(world_position)
	preview_valid = grid_map.can_place(active_definition.footprint, preview_cell)
	if preview:
		preview.global_position = grid_map.cell_to_world(preview_cell, preview_height)
	placement_changed.emit(preview_valid, preview_cell)

func commit() -> Node3D:
	if not preview_valid or not active_definition or not grid_map:
		return null
	var building := preview
	preview = null
	building.global_position = grid_map.cell_to_world(preview_cell)
	if not grid_map.set_occupied(active_definition.footprint, preview_cell, true):
		building.queue_free()
		return null
	active_definition = null
	building_placed.emit(building, preview_cell)
	return building

func cancel() -> void:
	if preview:
		preview.queue_free()
	preview = null
	active_definition = null
	preview_valid = false

func _make_placeholder(footprint: Vector2i) -> Node3D:
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(footprint.x * 2.0, 0.4, footprint.y * 2.0)
	body.mesh = mesh
	return body

