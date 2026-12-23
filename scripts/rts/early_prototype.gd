extends Node3D

## Small playable validation scene for the RTS foundation.

@onready var grid_map: RTSGridMap = $GridMap
var camera: Camera3D
var selected_unit: RTSUnitAgent
var building_preview: MeshInstance3D
var building_mode := false
var status_label: Label

const MAP_WIDTH := 24
const MAP_HEIGHT := 18

func _ready() -> void:
	_build_lighting_and_camera()
	_build_ground()
	_build_grid_visual()
	_build_obstacles()
	_spawn_units()
	_build_hud()
	_create_building_preview()
	_update_status("已选择先锋单位。左键移动，按 B 进入建筑摆放。")

func _build_lighting_and_camera() -> void:
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101820")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8aa0b5")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.environment = env
	add_child(environment)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	light.light_color = Color("ffe0b2")
	light.light_energy = 1.2
	light.shadow_enabled = true
	add_child(light)

	camera = Camera3D.new()
	camera.position = Vector3(0.0, 28.0, 25.0)
	camera.look_at_from_position(camera.position, Vector3(0.0, 0.0, 0.0), Vector3.UP)
	camera.current = true
	camera.fov = 48.0
	add_child(camera)

func _build_ground() -> void:
	var ground := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(MAP_WIDTH * grid_map.cell_size, 0.25, MAP_HEIGHT * grid_map.cell_size)
	ground.mesh = mesh
	ground.position = Vector3(0.0, -0.18, 0.0)
	ground.material_override = _material(Color("202a31"), Color("000000"), 0.95)
	add_child(ground)

func _build_grid_visual() -> void:
	var material := _material(Color(0.25, 0.48, 0.55, 0.32), Color("07141b"), 0.8)
	for x in range(MAP_WIDTH + 1):
		var line := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.025, 0.012, MAP_HEIGHT * grid_map.cell_size)
		line.mesh = mesh
		line.position = Vector3(grid_map.map_origin.x + x * grid_map.cell_size, 0.01, 0.0)
		line.material_override = material
		add_child(line)
	for y in range(MAP_HEIGHT + 1):
		var line := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(MAP_WIDTH * grid_map.cell_size, 0.012, 0.025)
		line.mesh = mesh
		line.position = Vector3(0.0, 0.012, grid_map.map_origin.z + y * grid_map.cell_size)
		line.material_override = material
		add_child(line)

func _build_obstacles() -> void:
	var blocks := [Vector2i(8, 6), Vector2i(9, 6), Vector2i(10, 6), Vector2i(8, 7), Vector2i(10, 7), Vector2i(8, 8), Vector2i(9, 8), Vector2i(10, 8)]
	for cell in blocks:
		grid_map.set_walkable(cell, false)
		var block := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(grid_map.cell_size * 0.9, 1.4, grid_map.cell_size * 0.9)
		block.mesh = mesh
		block.position = grid_map.cell_to_world(cell, 0.7)
		block.material_override = _material(Color("46525b"), Color("11151a"), 0.9)
		add_child(block)

func _spawn_units() -> void:
	var unit_positions := [Vector2i(3, 4), Vector2i(4, 4), Vector2i(3, 5)]
	for i in unit_positions.size():
		var unit := RTSUnitAgent.new()
		unit.name = "Unit_%02d" % (i + 1)
		unit.grid_map = grid_map
		unit.move_speed = 5.0
		unit.position = grid_map.cell_to_world(unit_positions[i], 0.65)
		var mesh_instance := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.1, 1.25, 1.1)
		mesh_instance.mesh = mesh
		mesh_instance.material_override = _material(Color("d9e3e6") if i == 0 else Color("6fa8b5"), Color("0a2028"), 0.72)
		unit.add_child(mesh_instance)
		var marker := MeshInstance3D.new()
		var marker_mesh := BoxMesh.new()
		marker_mesh.size = Vector3(1.3, 0.04, 1.3)
		marker.mesh = marker_mesh
		marker.position.y = -0.61
		marker.material_override = _material(Color("e69a4d") if i == 0 else Color("4d7884"), Color("301d0e"), 0.7)
		unit.add_child(marker)
		add_child(unit)
		if i == 0:
			selected_unit = unit

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	status_label = Label.new()
	status_label.position = Vector2(24, 20)
	status_label.add_theme_font_size_override("font_size", 20)
	status_label.add_theme_color_override("font_color", Color("e9f0ee"))
	status_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	status_label.add_theme_constant_override("shadow_offset_x", 2)
	status_label.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(status_label)
	var hint := Label.new()
	hint.text = "RTS FOUNDATION TEST  |  左键移动单位  |  B 建造模式  |  Esc 取消"
	hint.position = Vector2(24, 50)
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color("8fa6ad"))
	layer.add_child(hint)

func _create_building_preview() -> void:
	building_preview = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(3.6, 1.5, 3.6)
	building_preview.mesh = mesh
	building_preview.material_override = _material(Color(0.25, 0.9, 0.55, 0.48), Color("143824"), 0.7)
	building_preview.visible = false
	add_child(building_preview)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_B:
			building_mode = not building_mode
			building_preview.visible = building_mode
			_update_status("建筑摆放模式。左键确认，Esc 取消。" if building_mode else "已退出建筑摆放模式。")
		if event.keycode == KEY_ESCAPE and building_mode:
			building_mode = false
			building_preview.visible = false
			_update_status("已取消建筑摆放。")
	if event is InputEventMouseMotion and building_mode:
		_update_building_preview(event.position)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var world: Variant = _screen_to_ground(event.position)
		if world == null:
			return
		if building_mode:
			_place_building(world)
		elif selected_unit:
			selected_unit.move_to(world)
			_update_status("移动命令已下达。")

func _update_building_preview(screen_position: Vector2) -> void:
	var world: Variant = _screen_to_ground(screen_position)
	if world == null:
		return
	var cell := grid_map.world_to_cell(world)
	building_preview.position = grid_map.cell_to_world(cell, 0.75)
	var valid := grid_map.can_place(Vector2i(2, 2), cell)
	building_preview.material_override = _material(Color(0.25, 0.9, 0.55, 0.48) if valid else Color(0.95, 0.25, 0.2, 0.48), Color("143824") if valid else Color("451316"), 0.7)

func _place_building(world: Vector3) -> void:
	var cell := grid_map.world_to_cell(world)
	if not grid_map.set_occupied(Vector2i(2, 2), cell, true):
		_update_status("这里无法放置建筑。")
		return
	var building := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(3.6, 1.5, 3.6)
	building.mesh = mesh
	building.position = grid_map.cell_to_world(cell, 0.75)
	building.material_override = _material(Color("b86c3a"), Color("32170d"), 0.78)
	add_child(building)
	_update_status("建筑已放置。按 B 继续摆放。")

func _screen_to_ground(screen_position: Vector2):
	var ray_origin := camera.project_ray_origin(screen_position)
	var ray_direction := camera.project_ray_normal(screen_position)
	if abs(ray_direction.y) < 0.001:
		return null
	var distance := -ray_origin.y / ray_direction.y
	if distance < 0.0:
		return null
	return ray_origin + ray_direction * distance

func _update_status(message: String) -> void:
	if status_label:
		status_label.text = message

func _material(color: Color, emission: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if emission != Color("000000"):
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = 0.35
	return material
