class_name IndustrialModels
extends Node3D

## Small modular industrial silhouettes. Origin is at ground level.
const DARK := Color("162333")
const STEEL := Color("3c5267")
const PANEL := Color("91a4b2")
const PAINT := Color("d6dcdf")
const LAMP := Color("60ebff")
const GOLD := Color("ffa827")
var _materials: Dictionary[Color, StandardMaterial3D] = {}

func _piece(shape: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	if not _materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color.darkened(0.13)
		mat.roughness = 0.69
		mat.metallic = 0.26
		mat.normal_enabled = true
		mat.normal_texture = preload("res://assets/city/normal.png")
		mat.normal_scale = 0.24
		mat.uv1_scale = Vector3(.22,.22,1)
		mat.albedo_texture = preload("res://assets/city/paint.png")
		mat.uv1_offset = Vector3(.014,.014,0)
		if color == LAMP:
			mat.emission_enabled = true
			mat.emission = color
		_materials[color] = mat
	part.material_override = _materials[color]
	add_child(part)
	part.position = at
	return part

func _box(at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _piece(mesh, at, tint)

func _disc(at: Vector3, radius: float, height: float, tint: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 12
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	return _piece(mesh, at, tint)

func structure(blueprint: RTSBuildingDefinition) -> void:
	var w := blueprint.footprint.x * 2.0 - 0.24
	var d := blueprint.footprint.y * 2.0 - 0.24
	var tint := blueprint.accent
	_box(Vector3(0, 0.14, 0), Vector3(w, 0.28, d), DARK)
	_box(Vector3(0, 0.32, 0), Vector3(w - 0.24, 0.14, d - 0.24), STEEL)
	for x in [-1, 1]:
		for z in [-1, 1]:
			_box(Vector3(x * (w / 2 - 0.23), 0.4, z * (d / 2 - 0.23)), Vector3(0.38, 0.32, 0.38), tint)
	match blueprint.building_id:
		&"barracks":
			_box(Vector3(0, 0.98, -0.15), Vector3(3.22, 1.3, 2.61), PANEL)
			_box(Vector3(0, 1.73, -0.15), Vector3(3.35, 0.26, 2.8), STEEL)
			for i in 3:
				_box(Vector3(-1.1 + i * 1.1, 1.97, -0.15), Vector3(0.87, 0.28, 2.73), PAINT)
			_box(Vector3(0, 2.14, 0.55), Vector3(3.1, 0.09, 0.42), tint)
			_gate(1.38, 1.22, tint)
		&"factory":
			_box(Vector3(-0.65, 1.21, 0), Vector3(3.75, 1.78, 3.05), STEEL)
			_box(Vector3(-0.65, 2.18, 0), Vector3(3.85, 0.23, 3.14), PANEL)
			for i in 6:
				_box(Vector3(i * 0.53 - 2, 2.36, -0.25), Vector3(0.3, 0.18, 1.84), DARK)
			for z in [-0.85, 0.62]:
				_disc(Vector3(1.89, 1.6, z), 0.51, 2.5, STEEL)
				_disc(Vector3(1.89, 2.56, z), 0.54, 0.36, tint)
				_disc(Vector3(1.89, 2.88, z), 0.42, 0.17, DARK)
			_gate(3.8, 1.56, tint, -0.65)
		&"hangar":
			_disc(Vector3(0, 0.67, 0), 1.73, 0.55, PANEL)
			_disc(Vector3(0, 1, 0), 1.6, 0.13, tint)
			_disc(Vector3(0, 1.1, 0), 1.36, 0.12, DARK)
			for x in [-0.52, 0.52]:
				_box(Vector3(x, 1.2, 0), Vector3(0.23, 0.06, 1.6), PAINT)
			_box(Vector3(0, 1.2, 0), Vector3(1.1, 0.06, 0.22), PAINT)
			for x in [-1.44, 1.44]:
				_box(Vector3(x, 1.2, -1.44), Vector3(0.39, 1.8, 0.39), STEEL)
				_box(Vector3(x, 2.18, -1.44), Vector3(0.4, 0.2, 0.4), LAMP)
		&"power_station":
			_box(Vector3(0, 1.08, 0), Vector3(w - 0.42, 1.65, d - 0.42), STEEL)
			_box(Vector3(0, 1.98, 0), Vector3(w - 0.2, 0.18, d - 0.2), PANEL)
			for x in [-0.78, 0.78]:
				_disc(Vector3(x, 1.18, 0.38), 0.42, 1.72, DARK).rotation.z = PI / 2
				_box(Vector3(x, 1.95, 0.38), Vector3(0.14, 0.16, 0.14), LAMP)
			_box(Vector3(0, 2.36, 0), Vector3(0.16, 0.72, 0.16), LAMP)
			_box(Vector3(0, 2.68, 0), Vector3(0.84, 0.08, 0.08), LAMP)
		&"dormitory":
			_box(Vector3(0, 1.18, 0), Vector3(w - 0.32, 1.82, d - 0.32), PANEL)
			_box(Vector3(0, 2.15, 0), Vector3(w - 0.12, 0.2, d - 0.12), STEEL)
			for x in [-1.08, 0, 1.08]:
				for z in [-0.76, 0.76]:
					_box(Vector3(x, 1.34, z), Vector3(0.52, 0.42, 0.08), LAMP)
			_box(Vector3(0, 2.42, 0), Vector3(1.72, 0.12, 0.12), PAINT)
		&"trading_post":
			_box(Vector3(0, 0.98, 0), Vector3(w - 0.32, 1.38, d - 0.32), PANEL)
			_box(Vector3(0, 1.78, 0), Vector3(w - 0.08, 0.22, d - 0.08), STEEL)
			_box(Vector3(0, 1.34, d * 0.5 - 0.18), Vector3(w - 0.72, 0.22, 0.18), GOLD)
			for x in [-0.8, 0, 0.8]:
				_box(Vector3(x, 0.66, d * 0.5 - 0.18), Vector3(0.24, 0.52, 0.22), DARK)
			_box(Vector3(0, 2.25, 0), Vector3(0.14, 0.64, 0.14), GOLD)
			_box(Vector3(0, 2.52, 0), Vector3(0.72, 0.1, 0.1), GOLD)
		&"manufactory":
			_box(Vector3(0, 0.96, 0), Vector3(w - 0.28, 1.4, d - 0.28), STEEL)
			_box(Vector3(0, 1.78, 0), Vector3(w - 0.1, 0.2, d - 0.1), PANEL)
			_box(Vector3(0, 0.58, 0.12), Vector3(w - 0.72, 0.12, 0.7), DARK)
			for x in [-0.9, 0, 0.9]:
				_disc(Vector3(x, 0.78, 0.12), 0.22, 0.16, GOLD).rotation.z = PI / 2
			for x in [-0.74, 0.74]:
				_disc(Vector3(x, 2.28, -0.3), 0.32, 1.0, DARK)
				_box(Vector3(x, 2.84, -0.3), Vector3(0.12, 0.16, 0.12), LAMP)
		&"recruitment_center":
			_box(Vector3(0, 1.06, 0), Vector3(w - 0.3, 1.58, d - 0.3), PANEL)
			_box(Vector3(0, 1.95, 0), Vector3(w - 0.1, 0.2, d - 0.1), STEEL)
			_box(Vector3(0, 2.42, 0), Vector3(0.28, 1.0, 0.28), DARK)
			_disc(Vector3(0, 2.98, 0), 0.54, 0.14, Color("c49cff"))
			for side in [-1, 1]:
				_box(Vector3(side * (w * 0.28), 1.25, d * 0.5 - 0.16), Vector3(0.42, 0.56, 0.12), LAMP)

func _gate(width: float, z: float, tint: Color, x := 0.0) -> void:
	_box(Vector3(x, 0.98, z), Vector3(width, 1.22, 0.16), DARK)
	_box(Vector3(x, 1.61, z), Vector3(width + 0.22, 0.22, 0.27), tint)
	for n in 4:
		_box(Vector3(x, 0.56 + n * 0.23, z + 0.1), Vector3(width - 0.22, 0.14, 0.08), STEEL)

func _spin(part: MeshInstance3D, duration: float) -> void:
	part.create_tween().set_loops().tween_property(part, "rotation:y", TAU, duration).from(0.0)

func vehicle(kind: StringName, hostile := false) -> void:
	if kind == &"drone":
		_box(Vector3.ZERO, Vector3(0.95, 0.46, 1.14), STEEL)
		_box(Vector3(0, 0.22, 0), Vector3(0.65, 0.16, 1), Color("c295ff"))
		for x in [-1, 1]:
			_box(Vector3(0, 0, 0), Vector3(2.41, 0.13, 0.15), DARK).rotation.y = x * PI / 4
			for z in [-1, 1]:
				var hub := Vector3(x * 0.84, 0.11, z * 0.84)
				_disc(hub, 0.31, 0.24, DARK)
				_spin(_box(hub + Vector3.UP * 0.17, Vector3(1.06, 0.07, 0.15), LAMP), 0.24)
		return
	var tank := kind == &"tank"
	var length := 2.1 if tank else 1.75
	var width := 1.35 if tank else 1.1
	_box(Vector3(0, 0.59, 0), Vector3(width, 0.68, length), Color("db3934") if hostile else PANEL)
	for side in [-1, 1]:
		var x: float = side * width * 0.53
		if tank:
			_box(Vector3(x, 0.38, 0), Vector3(0.39, 0.76, length + 0.2), DARK)
		else:
			for i in 3:
				_disc(Vector3(x, 0.38, (i - 1) * length * 0.35), 0.36, 0.35, DARK).rotation.z = PI / 2
		_box(Vector3(x * 0.73, 0.61, length / 2), Vector3(0.22, 0.16, 0.08), LAMP)
	_disc(Vector3(0, 1.04, 0), width * 0.47, 0.41, Color("ff5448") if hostile else (GOLD if tank else LAMP))
	_box(Vector3(0, 1.1, -0.83), Vector3(0.21, 0.21, 1.9 if tank else 1.3), DARK)
