class_name OreDeposit
extends MeshInstance3D

signal mined(amount: int, faction: StringName)
signal depleted(deposit: OreDeposit, faction: StringName)

@export var remaining := 60
var cell: Vector2i

func extract(requested: int, faction: StringName) -> void:
	if remaining <= 0 or requested <= 0:
		return
	var amount := mini(remaining, requested)
	remaining -= amount
	mined.emit(amount, faction)
	if remaining == 0:
		depleted.emit(self, faction)
		queue_free()

## Approach a reachable side, never the occupied ore tile itself.
func approach(grid: RTSGridMap, start: Vector3) -> Vector3:
	var best := Vector3.INF
	var cost := INF
	for offset in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var neighbor: Vector2i = cell + offset
		if grid.high(cell) != grid.high(neighbor) or not grid.is_walkable(neighbor) or grid.is_occupied(neighbor):
			continue
		var goal := grid.cell_to_world(neighbor)
		var path := grid.find_path(start, goal)
		if path.is_empty():
			continue
		var length := start.distance_to(path[0])
		for i in range(1, path.size()):
			length += path[i - 1].distance_to(path[i])
		if length < cost:
			best = goal
			cost = length
	return best
