class_name RTSBuildingDefinition
extends Resource

@export var building_id: StringName
@export var display_name: String = "Building"
@export var footprint: Vector2i = Vector2i.ONE
@export var scene: PackedScene

@export_range(1, 10000) var max_health := 400
@export var cost: int = 0
@export var accent: Color = Color.WHITE
@export var products: Array[OperatorTemplate] = []

## Facilities use this lightweight category to expose their RTS action panel.
## It deliberately stays data-driven so a game-jam level can add a new facility
## without changing the placement code.
@export var category: StringName = &"production"
@export_range(1, 3) var max_level := 3
@export var power_output := 0
@export var operator_capacity := 0
@export var originium_conversion_rate := 0
@export var lmd_conversion_rate := 0
@export var research_bonus := 0
@export var elite_recruitment := false
