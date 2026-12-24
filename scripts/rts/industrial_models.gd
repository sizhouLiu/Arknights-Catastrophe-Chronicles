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
		mat.albedo_color = color.darkened(0.23)
		mat.roughness = 0.68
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
		&"hq":
			for side in [-1, 1]:
				var first_part := get_child_count()
				var x: float = side * 1.97
				_box(Vector3(x, 1, 0), Vector3(1.13, 1.25, 4.45), PANEL)
				_box(Vector3(x, 1.7, 0), Vector3(1.18, 0.18, 4.5), tint)
				for n in 5:
					_box(Vector3(x, 1.82, n * 0.45 - 1.7), Vector3(0.89, 0.1, 0.23), DARK)
				# Both wings slide out from under the raised command deck.
				for i in range(first_part, get_child_count()):
					var part := get_child(i) as MeshInstance3D
					part.position.x = side * 0.6
					var unfold := part.create_tween()
					unfold.tween_interval(0.18)
					unfold.tween_property(part, "position:x", x, 0.52).set_trans(Tween.TRANS_SINE)
			_box(Vector3(0, 1.1, -0.3), Vector3(3.2, 1.7, 3.7), STEEL)
			_box(Vector3(0, 2, -0.45), Vector3(3.3, 0.38, 3.2), DARK)
			_box(Vector3(0, 2, 1.17), Vector3(2.9, 0.2, 0.08), LAMP)
			_box(Vector3(0, 2.39, -0.4), Vector3(3.55, 0.42, 3.36), PAINT)
			_box(Vector3(0, 2.65, -0.4), Vector3(0.66, 0.13, 3.3), tint)
			_disc(Vector3(-0.85, 2.97, -1.4), 0.11, 1.1, DARK)
			var radar := _box(Vector3(-0.85, 3.57, -1.4), Vector3(1.5, 0.39, 0.16), LAMP)
			_spin(radar, 4.0)
			_gate(1.6, 1.58, tint)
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
	var carrier := kind == &"carrier"
	var tank := kind == &"tank"
	var length := 3.4 if carrier else 2.1 if tank else 1.75
	var width := 1.9 if carrier else 1.35 if tank else 1.1
	_box(Vector3(0, 0.59, 0), Vector3(width, 0.68, length), Color("db3934") if hostile else PANEL)
	for side in [-1, 1]:
		var x: float = side * width * 0.53
		if tank:
			_box(Vector3(x, 0.38, 0), Vector3(0.39, 0.76, length + 0.2), DARK)
		else:
			for i in 3:
				_disc(Vector3(x, 0.38, (i - 1) * length * 0.35), 0.36, 0.35, DARK).rotation.z = PI / 2
		_box(Vector3(x * 0.73, 0.61, length / 2), Vector3(0.22, 0.16, 0.08), LAMP)
	if carrier:
		_box(Vector3(0, 1.15, 0.93), Vector3(1.84, 0.57, 1.02), DARK)
		_box(Vector3(0, 1.49, 0.93), Vector3(2, 0.21, 1.14), GOLD)
		_box(Vector3(0, 1.29, -0.68), Vector3(2.1, 0.93, 2), STEEL)
		for x in [-0.7, 0, 0.7]:
			_box(Vector3(x, 1.83, -0.68), Vector3(0.47, 0.21, 2), GOLD)
	else:
		_disc(Vector3(0, 1.04, 0), width * 0.47, 0.41, Color("ff5448") if hostile else (GOLD if tank else LAMP))
		_box(Vector3(0, 1.1, -0.83), Vector3(0.21, 0.21, 1.9 if tank else 1.3), DARK)
