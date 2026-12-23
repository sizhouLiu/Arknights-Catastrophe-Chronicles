class_name RTSMapEditor
extends Node

## Runtime map editing API. The same methods can later be wired to an editor tool UI.

@export var grid_map_path: NodePath
var grid_map: RTSGridMap

func _ready() -> void:
	grid_map = get_node_or_null(grid_map_path) as RTSGridMap

func paint_walkable(cell: Vector2i, walkable: bool) -> void:
	if grid_map:
		grid_map.set_walkable(cell, walkable)

func paint_rect(area: Rect2i, walkable: bool) -> void:
	if not grid_map:
		return
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			grid_map.set_walkable(Vector2i(x, y), walkable)

func export_layout() -> Dictionary:
	if not grid_map:
		return {}
	var cells: Array[Dictionary] = []
	for y in range(grid_map.grid_size.y):
		for x in range(grid_map.grid_size.x):
			var cell := Vector2i(x, y)
			if not grid_map.is_walkable(cell):
				cells.append({"x": x, "y": y, "walkable": false})
	return {"grid_size": grid_map.grid_size, "cell_size": grid_map.cell_size, "blocked_cells": cells}

