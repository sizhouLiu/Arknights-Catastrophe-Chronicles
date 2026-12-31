class_name IndustrialModels
extends Node3D

## Shared static facilities. Mobile models have their own rigs.
const District := preload("res://scripts/art/district.gd")
static var _coatings := {}

func structure(blueprint: RTSBuildingDefinition, hostile := false) -> void:
	if not _coatings.has(hostile):
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://scripts/art/outpost.gdshader")
		paint.set_shader_parameter("paint",preload("res://assets/city/paint.png"))
		paint.set_shader_parameter("stains",preload("res://assets/city/stains.jpg"))
		paint.set_shader_parameter("metal",preload("res://assets/city/alloy.jpg"))
		paint.set_shader_parameter("hostile",hostile)
		_coatings[hostile] = paint
	var building := District.piece(blueprint.building_id)
	building.material_override = _coatings[hostile]
	add_child(building)
	District.contact(self,blueprint.footprint.x*2.48,blueprint.footprint.y*2.48,.041)
