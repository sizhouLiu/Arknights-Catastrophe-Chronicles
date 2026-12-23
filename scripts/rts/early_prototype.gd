extends Node3D

## Small playable validation scene for the RTS foundation.

@onready var grid_map: RTSGridMap = $GridMap
var camera: Camera3D
var selected_unit: RTSCombatUnit
var selected_units: Array[RTSCombatUnit] = []
var building_preview: MeshInstance3D
var building_mode := false
var status_label: Label
var resource_label: Label
var selection_label: Label
var health_label: Label
var command_label: Label
var selection_box: Panel
var _selecting := false
var _selection_start := Vector2.ZERO
var _selection_end := Vector2.ZERO
var _last_command := "待命"
var resources := 100
var enemy_units: Array[RTSCombatUnit] = []
var placed_buildings := 0

const MAP_WIDTH := 24
const MAP_HEIGHT := 18

func _ready() -> void:
	_build_lighting_and_camera()
	_build_ground()
	_build_grid_visual()
	_build_obstacles()
	_build_resource_crystals()
	_spawn_units()
	_spawn_enemy_units()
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

func _build_resource_crystals() -> void:
	for cell in [Vector2i(17, 3), Vector2i(18, 3), Vector2i(17, 4)]:
		var crystal := MeshInstance3D.new()
		var mesh := PrismMesh.new()
		mesh.size = Vector3(1.15, 2.2, 1.15)
		mesh.left_to_right = 0.35
		crystal.mesh = mesh
		crystal.position = grid_map.cell_to_world(cell, 1.1)
		crystal.rotation_degrees = Vector3(0.0, 45.0, 0.0)
		crystal.material_override = _material(Color("d77d59"), Color("7a241c"), 0.32)
		add_child(crystal)

func _spawn_units() -> void:
	var unit_positions := [Vector2i(3, 4), Vector2i(4, 4), Vector2i(3, 5)]
	for i in unit_positions.size():
		var unit := RTSCombatUnit.new()
		unit.name = "Unit_%02d" % (i + 1)
		unit.faction = &"player"
		unit.max_health = 100.0
		unit.attack_damage = 18.0
		unit.attack_range = 3.6
		unit.grid_map = grid_map
		unit.move_speed = 5.0
		unit.position = grid_map.cell_to_world(unit_positions[i], 0.65)
		_add_unit_model(unit, Color("d9e3e6") if i == 0 else Color("6fa8b5"), Color("e69a4d") if i == 0 else Color("4d7884"))
		add_child(unit)
		if i == 0:
			selected_unit = unit
		selected_units.append(unit)
		unit.set_selected(true)

func _spawn_enemy_units() -> void:
	for i in 2:
		var unit := RTSCombatUnit.new()
		unit.name = "Enemy_%02d" % (i + 1)
		unit.faction = &"enemy"
		unit.max_health = 70.0
		unit.attack_damage = 9.0
		unit.attack_range = 3.2
		unit.grid_map = grid_map
		unit.move_speed = 3.2
		unit.position = grid_map.cell_to_world(Vector2i(18 + i, 12), 0.65)
		_add_unit_model(unit, Color("9c4d4d"), Color("e05a47"))
		unit.defeated.connect(_on_enemy_defeated)
		add_child(unit)
		enemy_units.append(unit)

func _add_unit_model(unit: RTSCombatUnit, body_color: Color, marker_color: Color) -> void:
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(1.1, 1.25, 1.1)
	body.mesh = body_mesh
	body.material_override = _material(body_color, body_color.darkened(0.75), 0.72)
	unit.add_child(body)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.42
	head_mesh.height = 0.72
	head.mesh = head_mesh
	head.position.y = 0.82
	head.material_override = _material(body_color.lightened(0.12), Color("000000"), 0.8)
	unit.add_child(head)
	var marker := MeshInstance3D.new()
	var marker_mesh := BoxMesh.new()
	marker_mesh.size = Vector3(1.3, 0.04, 1.3)
	marker.mesh = marker_mesh
	marker.position.y = -0.61
	marker.material_override = _material(marker_color, marker_color.darkened(0.7), 0.7)
	unit.add_child(marker)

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
	resource_label = Label.new()
	resource_label.position = Vector2(24, 78)
	resource_label.add_theme_font_size_override("font_size", 16)
	resource_label.add_theme_color_override("font_color", Color("f0b368"))
	layer.add_child(resource_label)
	var hint := Label.new()
	hint.text = "左键点击/拖拽框选  |  右键移动或攻击  |  B 建造模式  |  Esc 取消"
	hint.position = Vector2(24, 50)
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color("8fa6ad"))
	layer.add_child(hint)
	var bottom_panel := ColorRect.new()
	bottom_panel.color = Color(0.025, 0.055, 0.07, 0.9)
	bottom_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_panel.offset_left = 0.0
	bottom_panel.offset_top = -86.0
	bottom_panel.offset_right = 0.0
	bottom_panel.offset_bottom = 0.0
	bottom_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bottom_panel)
	selection_label = Label.new()
	selection_label.position = Vector2(24, -76)
	selection_label.add_theme_font_size_override("font_size", 16)
	selection_label.add_theme_color_override("font_color", Color("dce8e8"))
	layer.add_child(selection_label)
	health_label = Label.new()
	health_label.position = Vector2(24, -48)
	health_label.add_theme_font_size_override("font_size", 15)
	health_label.add_theme_color_override("font_color", Color("9fc4c7"))
	layer.add_child(health_label)
	command_label = Label.new()
	command_label.position = Vector2(420, -62)
	command_label.add_theme_font_size_override("font_size", 15)
	command_label.add_theme_color_override("font_color", Color("f0b368"))
	layer.add_child(command_label)
	selection_box = Panel.new()
	selection_box.visible = false
	selection_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var selection_style := StyleBoxFlat.new()
	selection_style.bg_color = Color(0.2, 0.75, 0.85, 0.16)
	selection_style.border_color = Color(0.45, 0.9, 1.0, 0.9)
	selection_style.set_border_width_all(2)
	selection_box.add_theme_stylebox_override("panel", selection_style)
	layer.add_child(selection_box)
	_update_selection_ui()

func _create_building_preview() -> void:
	building_preview = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(3.6, 1.5, 3.6)
	building_preview.mesh = mesh
	building_preview.material_override = _material(Color(0.25, 0.9, 0.55, 0.48), Color("143824"), 0.7)
	building_preview.visible = false
	add_child(building_preview)
	_update_resource_label()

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
	if event is InputEventMouseMotion:
		if building_mode:
			_update_building_preview(event.position)
		elif _selecting:
			_selection_end = event.position
			_update_selection_box()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if building_mode and event.pressed:
			var build_world: Variant = _screen_to_ground(event.position)
			if build_world != null:
				_place_building(build_world)
			return
		if event.pressed:
			_selecting = true
			_selection_start = event.position
			_selection_end = event.position
			_update_selection_box()
		else:
			if not _selecting:
				return
			_selecting = false
			var drag_size := (_selection_end - _selection_start).abs()
			selection_box.visible = false
			if drag_size.x > 8.0 or drag_size.y > 8.0:
				_select_units_in_rect(Rect2(_selection_start, _selection_end - _selection_start).abs())
			else:
				var clicked_unit := _find_player_at_screen(event.position)
				if clicked_unit:
					_set_selected_units([clicked_unit])
				else:
					var move_world: Variant = _screen_to_ground(event.position)
					if move_world != null:
						_issue_move(move_world)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		var world: Variant = _screen_to_ground(event.position)
		if world == null or selected_units.is_empty():
			return
		var enemy := _find_enemy(world)
		if enemy:
			for unit in selected_units:
				if is_instance_valid(unit):
					unit.set_target(enemy)
			_last_command = "攻击 %s" % enemy.name
			_update_status("攻击命令已下达，%d 个单位正在接敌。" % selected_units.size())
		else:
			_issue_move(world)

func _find_player_at_screen(screen_position: Vector2) -> RTSCombatUnit:
	var closest: RTSCombatUnit
	var closest_distance := 34.0
	for unit in selected_units + _all_player_units():
		if not is_instance_valid(unit) or not unit.is_alive():
			continue
		if camera.is_position_behind(unit.global_position):
			continue
		var distance := camera.unproject_position(unit.global_position).distance_to(screen_position)
		if distance < closest_distance:
			closest = unit
			closest_distance = distance
	return closest

func _all_player_units() -> Array[RTSCombatUnit]:
	var result: Array[RTSCombatUnit] = []
	for node in get_children():
		if node is RTSCombatUnit and node.faction == &"player":
			result.append(node)
	return result

func _select_units_in_rect(rect: Rect2) -> void:
	var units: Array[RTSCombatUnit] = []
	for unit in _all_player_units():
		if camera.is_position_behind(unit.global_position):
			continue
		if rect.has_point(camera.unproject_position(unit.global_position)):
			units.append(unit)
	if units.is_empty():
		_update_status("框选范围内没有己方单位。")
	else:
		_set_selected_units(units)

func _set_selected_units(units: Array[RTSCombatUnit]) -> void:
	for unit in selected_units:
		if is_instance_valid(unit):
			unit.set_selected(false)
	selected_units.clear()
	for unit in units:
		if is_instance_valid(unit) and unit.is_alive():
			selected_units.append(unit)
			unit.set_selected(true)
	selected_unit = selected_units[0] if not selected_units.is_empty() else null
	_update_selection_ui()
	_update_status("已选中 %d 个单位。" % selected_units.size())

func _issue_move(world: Vector3) -> void:
	if selected_units.is_empty():
		return
	var columns := maxi(1, int(ceil(sqrt(float(selected_units.size())))))
	for index in selected_units.size():
		var row := index / columns
		var column := index % columns
		var offset := Vector3((column - (columns - 1) * 0.5) * 1.7, 0.0, (row - (columns - 1) * 0.5) * 1.7)
		var unit := selected_units[index]
		if is_instance_valid(unit):
			unit.set_target(null)
			unit.move_to(world + offset)
	_last_command = "移动编队"
	_update_status("移动命令已下达，%d 个单位正在前往目标点。" % selected_units.size())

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
	if resources < 25:
		_update_status("资源不足，需要 25 点资源。")
		return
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
	resources -= 25
	placed_buildings += 1
	_update_resource_label()
	_update_status("建筑已放置。按 B 继续摆放。")

func _find_enemy(world: Vector3) -> RTSCombatUnit:
	var closest: RTSCombatUnit
	var closest_distance := 3.0
	for enemy in enemy_units:
		if is_instance_valid(enemy) and enemy.is_alive():
			var distance := enemy.global_position.distance_to(world)
			if distance < closest_distance:
				closest = enemy
				closest_distance = distance
	return closest

func _on_enemy_defeated(_unit: RTSCombatUnit) -> void:
	resources += 15
	_update_resource_label()
	_update_status("敌方单位已消灭，获得 15 点资源。")

func _update_resource_label() -> void:
	if resource_label:
		resource_label.text = "资源 %03d   建筑 %02d   敌方剩余 %02d" % [resources, placed_buildings, _living_enemy_count()]

func _living_enemy_count() -> int:
	var count := 0
	for enemy in enemy_units:
		if is_instance_valid(enemy) and enemy.is_alive():
			count += 1
	return count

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
	if command_label:
		command_label.text = "命令  " + _last_command

func _update_selection_box() -> void:
	if not selection_box:
		return
	var rect := Rect2(_selection_start, _selection_end - _selection_start).abs()
	selection_box.position = rect.position
	selection_box.size = rect.size
	selection_box.visible = _selecting and rect.size.length() > 0.0

func _update_selection_ui() -> void:
	if not selection_label:
		return
	selection_label.text = "选中单位  %02d" % selected_units.size()
	var health_total := 0.0
	var max_health_total := 0.0
	for unit in selected_units:
		if is_instance_valid(unit):
			health_total += unit.health
			max_health_total += unit.max_health
	health_label.text = "生命  %03d / %03d" % [roundi(health_total), roundi(max_health_total)]

func _material(color: Color, emission: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if emission != Color("000000"):
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = 0.35
	return material
