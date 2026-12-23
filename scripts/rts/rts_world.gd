class_name RTSWorld
extends Node3D

## Single entry point for future selection, commands, placement, and map systems.

@onready var grid_map: RTSGridMap = $GridMap
@onready var placement: RTSBuildingPlacement = $BuildingPlacement

func issue_move(unit: RTSUnitAgent, target_world: Vector3) -> void:
	if unit:
		unit.move_to(target_world)

func begin_building(definition: RTSBuildingDefinition) -> void:
	placement.begin(definition)

