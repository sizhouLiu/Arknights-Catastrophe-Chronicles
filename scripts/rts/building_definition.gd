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
