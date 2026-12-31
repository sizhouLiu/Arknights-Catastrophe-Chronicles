extends Node3D

## Battle scene. Opening the editor suspends this match until resume or playtest.
@export_file("*.json") var level_path := "res://data/maps/切尔诺伯格·第七区.json"
@export var start_in_editor := false
const District = preload("res://scripts/art/district.gd")
var level: RTSLevel
var editor: Control
var _focus := Vector3.ZERO
## Target zoom. The rig eases toward it each frame through _view_zoom.
var _zoom := 1.0
var _view_zoom := 1.0
var _zoom_anchor := Vector2(-1,-1)
var _zoom_ground: Variant = null
const ZOOM_MIN := 0.32
const ZOOM_MAX := 1.5
const RIG_DISTANCE := 46.0
const EDGE_WIDTH := 22.0
var _edge_pointer := Vector2(-1,-1)
var _pan := false
var _large := false
var _atmosphere: Environment

@export var enemy_ai_enabled := true
var _vision_timer := 0.0
var spacing: RTSUnitSpacing
var commander: EnemyCommander
var enemy_sites := 0
var match_finished := false
var _reward_claimed := false
var enemy_defeated_total := 0
var meta: Node
var mission := -1
## Operator numbers chosen on the formation page. Empty keeps the seven-class training roster.
var squad: Array = []
const FieldCommand := preload("res://scripts/meta/field_command.gd")
var field: FieldCommand

@onready var grid_map: RTSGridMap = $GridMap
@onready var hud := $Interface/BattleHUD
var camera: Camera3D
var selected_units: Array[RTSCombatUnit] = []
var _last_group: Array[RTSCombatUnit] = []
var _last_center := Vector3.INF
var _last_command_frame := -100
var _last_aggressive := false
var _last_revision := -1
var building_preview: MeshInstance3D
var _mode: StringName = &""
var _selecting := false
var _selection_start := Vector2.ZERO
var _attack_pointer := Vector2.ZERO
var originium := 100
## Compatibility alias retained for older tools and tests.
var resources: int:
	get: return originium
	set(value): originium = value
var lungmen_coins := 300
var research_points := 0
var deposits: Array[OreDeposit] = []
var enemy_units: Array[RTSCombatUnit] = []
var headquarters: RTSFacility
var facilities: Array[RTSFacility] = []
var active_site: RTSFacility
var plan: RTSBuildingDefinition
var placed_buildings := 0

const DEFAULT_HINT := "右键移动   /   A 攻击移动   /   右键晶矿采集"
const BASE := preload("res://data/buildings/hq.tres")
const PLANS: Array[RTSBuildingDefinition] = [
	preload("res://data/buildings/barracks.tres"),
	preload("res://data/buildings/factory.tres"),
	preload("res://data/buildings/hangar.tres"),
	preload("res://data/buildings/power_station.tres"),
	preload("res://data/buildings/dormitory.tres"),
	preload("res://data/buildings/trading_post.tres"),
	preload("res://data/buildings/manufactory.tres"),
	preload("res://data/buildings/recruitment_center.tres"),
]
const ROSTER := [
	preload("res://data/operators/vanguard.tres"),
	preload("res://data/operators/guard.tres"),
	preload("res://data/operators/defender.tres"),
	preload("res://data/operators/sniper.tres"),
	preload("res://data/operators/caster.tres"),
	preload("res://data/operators/medic.tres"),
	preload("res://data/operators/specialist.tres"),
]
const RAIDER := preload("res://data/operators/raider.tres")
## Summoned from the deployed base; mines on its own and never joins the opening roster.
const LOGISTICS := preload("res://data/operators/logistics.tres")

func _ready() -> void:
	meta = get_node_or_null("/root/MetaProgression")
	if mission >= 0:
		if not meta or not meta.unlocked(mission):
			process_mode = Node.PROCESS_MODE_DISABLED
			get_tree().change_scene_to_file.call_deferred("res://scenes/bridge.tscn")
			return
		level_path = meta.Campaign.path(mission)
	if meta:
		resources += 10*meta.rank_of("reserve")
	if not enemy_ai_enabled:
		level_path = "res://data/maps/前哨演练.json"
	if not level:
		level = RTSLevel.read(level_path)
	if not level or not level.validation_error().is_empty():
		if mission >= 0:
			process_mode = Node.PROCESS_MODE_DISABLED
			push_error("战役地图不可用："+level_path)
			get_tree().change_scene_to_file.call_deferred("res://scenes/bridge.tscn")
			return
		push_warning("地图读取失败，使用备用布局 " + level_path)
		level = RTSLevel.blank(Vector2i(96,72))
	grid_map.configure(level.size, level.highlands, level.ramps)
	_large = level.size.x > 24 or level.size.y > 18
	_build_lighting_and_camera()
	_build_ground()
	_build_obstacles()
	_build_resource_crystals()
	_spawn_units()
	_spawn_enemy_units()
	hud.command_requested.connect(_on_command)
	hud.meta_action.connect(_meta_action)
	hud.facility_action.connect(_facility_action)
	headquarters = _new_site(BASE)
	headquarters.mobile = true
	headquarters.move_speed = 3.9
	headquarters.position = grid_map.cell_to_world(level.points[0])
	headquarters.refresh_model()
	spacing = RTSUnitSpacing.new()
	spacing.grid = grid_map
	add_child(spacing)
	if enemy_ai_enabled:
		var vision := RTSVision.new()
		add_child(vision)
		vision.setup(grid_map,level.district == "sector07")
		vision.refresh(get_children())
		hud.vision = vision
	hud.track_units(camera, selected_units, deposits, facilities)
	_create_building_preview()
	_update_selection_ui()
	_update_status("按 B 选择基地车")
	_setup_navigation()
	field = FieldCommand.new()
	add_child(field)
	if meta:
		field.setup(self)
	if level.district == "sector07":
		add_child(preload("res://scripts/art/field_view.gd").new())
	if start_in_editor:
		open_editor()

func _setup_navigation() -> void:
	var button := Button.new()
	button.position = Vector2(16,84)
	button.custom_minimum_size = Vector2(149,29)
	button.text = "地图编辑器    /    F2"
	button.add_theme_font_size_override("font_size", 13)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_stylebox_override("normal", hud._style(Color("101e2bf5"), Color("446273")))
	button.add_theme_color_override("font_color", Color("7fdaff"))
	button.visible = mission < 0
	button.pressed.connect(open_editor)
	$Interface.add_child(button)
	if _large:
		var overview := RTSBattleMap.new()
		overview.setup(self)
		$Interface.add_child(overview)
		var tip := Label.new()
		tip.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		tip.offset_left = 16
		tip.offset_top = -100
		tip.offset_bottom = -14
		tip.add_theme_stylebox_override("normal",hud._style(Color("091729f2"),Color("375270")))
		tip.custom_minimum_size = Vector2(192,86)
		tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tip.clip_text = true
		tip.text = level.title + "   %d × %d" % [level.size.x,level.size.y] + "\n左键定位  ·  右键调兵"
		if level.district == "sector07":
			tip.text += "\nF4  近景  ·  ← →  切换"
		tip.add_theme_font_size_override("font_size", 12)
		tip.add_theme_color_override("font_color",Color("c3dbe2"))
		tip.add_theme_constant_override("line_spacing",5)
		tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		$Interface.add_child(tip)
	if editor:
		_attach_editor()

func _attach_editor() -> void:
	$Interface.add_child(editor)
	editor.resume_requested.connect(_resume_battle)
	editor.play_requested.connect(_play_level, CONNECT_DEFERRED)

func open_editor() -> void:
	if mission >= 0:
		_update_status("战役中不可编辑地图，请从舰桥进入自由作战")
		return
	if not editor:
		editor = preload("res://scripts/ui/level_editor.gd").new()
		editor.layout = level.copy()
		_attach_editor()
	_cancel_drag()
	_pan = false
	_edge_pointer = Vector2(-1,-1)
	process_mode = Node.PROCESS_MODE_DISABLED
	editor.show()

func _resume_battle() -> void:
	editor.hide()
	process_mode = Node.PROCESS_MODE_INHERIT

func _play_level(document: RTSLevel) -> void:
	var next = load("res://scenes/main.tscn").instantiate()
	next.level = document.copy()
	next.squad = squad.duplicate()
	if match_finished:
		next.mission = mission
	if editor:
		editor.hide()
		editor.resume_requested.disconnect(_resume_battle)
		editor.play_requested.disconnect(_play_level)
		$Interface.remove_child(editor)
		next.editor = editor
	get_tree().change_scene_to_node(next)


func _build_lighting_and_camera() -> void:
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101820")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8aa0b5")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	if level.district == "sector07":
		env.background_color = Color("d9c2aa")
		env.ambient_light_color = Color("b4bdd3")
		env.ambient_light_energy = 0.51
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 30.0
		env.fog_depth_end = 106.0
		env.fog_light_color = Color("bfab99")
		env.fog_density = 0.62
	_atmosphere = env
	environment.environment = env
	add_child(environment)

	var light := DirectionalLight3D.new()
	light.name = "Sun"
	light.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	light.light_color = Color("ffe0b2")
	light.light_energy = 1.2
	light.shadow_enabled = true
	if level.district == "sector07":
		light.rotation_degrees = Vector3(-42,35,0)
		light.light_color = Color("ffe2c2")
		light.light_energy = 0.59
		light.directional_shadow_max_distance = 86
		light.shadow_blur = 1.4
		light.shadow_opacity = .85
	add_child(light)

	camera = Camera3D.new()
	camera.position = Vector3(0.0, 35.0, 31.0)
	camera.look_at_from_position(camera.position, Vector3(0.0, 0.0, 5.2), Vector3.UP)
	camera.current = true
	add_child(camera)
	if _large:
		center_view(grid_map.cell_to_world(level.points[0]) + (Vector3(6,0,-3) if level.district == "sector07" else Vector3.RIGHT*10.0))
	else:
		center_view(Vector3.ZERO)
	get_viewport().size_changed.connect(_fit_map)
	_fit_map()

func center_view(point: Vector3) -> void:
	var half := -grid_map.map_origin
	var margin := Vector3(minf(half.x,17*_view_zoom),0,minf(half.z,9*_view_zoom))
	_focus = point.clamp(-half + margin,half - margin)
	var offset := _rig_offset(_view_zoom)
	camera.look_at_from_position(_focus+offset,_focus,Vector3.UP)
	if level.district == "sector07":
		var reach := offset.length()
		_atmosphere.fog_depth_begin = reach*.78
		_atmosphere.fog_depth_end = reach*2.7
		$Sun.directional_shadow_max_distance = maxf(60.0,reach*2.2)

## North-up RTS rig in the StarCraft II manner: a steep overview that tilts
## toward the horizon as the player zooms in on a fight.
func _rig_offset(z: float) -> Vector3:
	var t := clampf((z - ZOOM_MIN) / (1.0 - ZOOM_MIN), 0.0, 1.0)
	var pitch := deg_to_rad(lerpf(40.0, 57.0, t*t*(3.0-2.0*t)) + maxf(0.0, z - 1.0)*4.0)
	return Vector3(0, sin(pitch), cos(pitch)) * RIG_DISTANCE * z

func _zoom_by(factor: float, pointer: Vector2) -> void:
	var goal := clampf(_zoom * factor, ZOOM_MIN, ZOOM_MAX)
	if is_equal_approx(goal, _zoom):
		return
	_zoom = goal
	_zoom_anchor = pointer
	_zoom_ground = _screen_to_plane(pointer)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_edge_pointer = Vector2(-1,-1)
		_pan = false


func _edge_vector(pos: Vector2, bounds: Vector2) -> Vector2:
	if not Rect2(Vector2.ZERO,bounds).has_point(pos):
		return Vector2.ZERO
	var border := Vector2.ONE * EDGE_WIDTH
	var negative := (border - pos).max(Vector2.ZERO)
	var positive := (pos - bounds + border).max(Vector2.ZERO)
	return ((positive - negative) / EDGE_WIDTH).limit_length(1.0)

func _camera_input(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		_edge_pointer = event.position
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			_pan = event.pressed
			return true
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var step := pow(0.86, maxf(event.factor, 1.0))
			_zoom_by(step if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/step, event.position)
			return true
	# Trackpads: pinch or two-finger scroll.
	if event is InputEventMagnifyGesture:
		_zoom_by(1.0/event.factor, event.position)
		return true
	if event is InputEventPanGesture:
		_zoom_by(exp(event.delta.y*0.06), event.position)
		return true
	if _pan and event is InputEventMouseMotion:
		_zoom_ground = null
		center_view(_focus + _screen_to_plane(event.position - event.relative) - _screen_to_plane(event.position))
		return true
	if event is InputEventKey and event.pressed and event.keycode == KEY_SPACE:
		if not selected_units.is_empty():
			center_view(selected_units[0].position)
		elif active_site:
			center_view(active_site.position)
		elif headquarters:
			center_view(headquarters.position)
		return true
	return false

func _fit_map() -> void:
	_edge_pointer = Vector2(-1,-1)
	# Keep the near corners of the battlefield in view on narrower screens.
	var viewport_size := get_viewport().get_visible_rect().size
	var scale_factor := maxf(1.0, 1.56 * viewport_size.y / viewport_size.x)
	camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(24.0)) * scale_factor))

func _build_ground() -> void:
	var ground := MeshInstance3D.new()
	if grid_map.terrain:
		ground.mesh = grid_map.terrain.surface()
	else:
		var mesh := PlaneMesh.new()
		mesh.size = Vector2(grid_map.grid_size)*grid_map.cell_size
		ground.mesh = mesh
	var material := ShaderMaterial.new()
	if level.district == "sector07":
		material.shader = preload("res://scripts/art/pavement.gdshader")
		material.set_shader_parameter("pavement",preload("res://assets/city/sector07.jpg"))
		material.set_shader_parameter("asphalt",preload("res://assets/city/asphalt.jpg"))
		material.set_shader_parameter("asphalt_nr",preload("res://assets/city/asphalt_nr.jpg"))
		material.set_shader_parameter("dust",preload("res://assets/city/dust.jpg"))
		material.set_shader_parameter("dust_nr",preload("res://assets/city/dust_nr.jpg"))
		material.set_shader_parameter("stains",preload("res://assets/city/stains.jpg"))
	else:
		material.shader = preload("res://scripts/rts/terrain.gdshader")
		material.set_shader_parameter("grid_size",Vector2(grid_map.grid_size))
		material.set_shader_parameter("flat_map",grid_map.terrain == null)
	ground.material_override = material
	add_child(ground)

func _build_obstacles() -> void:
	if level.walls.is_empty():
		return
	if level.district == "sector07":
		var city := District.new()
		city.name = "Sector07"
		add_child(city)
		city.build(grid_map,level.walls)
		return
	# One draw batch even for large areas painted with the rectangle tool.
	var blocks := MultiMeshInstance3D.new()
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 6
	mesh.rings = 0
	mesh.top_radius = 0.77
	mesh.bottom_radius = 1.16
	mesh.height = 1.0
	mesh.material = _material(Color("354354"), Color("080f16"), 0.94)
	instances.mesh = mesh
	instances.instance_count = level.walls.size()
	var index := 0
	for cell in level.walls:
		grid_map.set_walkable(cell, false)
		# Stable fractured basalt silhouettes, independent of drawing order.
		var seed_value := hash(cell)
		var height := 0.85 + float(seed_value % 17)*0.07
		var basis := Basis(Vector3.UP,seed_value % 19 * 0.31)
		basis = basis.scaled(Vector3(grid_map.cell_size*0.5,height,grid_map.cell_size*0.5))
		instances.set_instance_transform(index,Transform3D(basis,grid_map.cell_to_world(cell,height*0.5)))
		index += 1
	blocks.multimesh = instances
	add_child(blocks)

func _build_resource_crystals() -> void:
	for cell in level.mines:
		if not enemy_ai_enabled and deposits.size() >= 3:
			continue
		var ore := OreDeposit.new()
		ore.cell = cell
		ore.remaining = level.mines[cell]
		grid_map.set_walkable(cell, false)
		ore.position = grid_map.cell_to_world(cell, 1.2)
		var crystal := District.piece("Shard")
		crystal.position.y = -1.2
		crystal.rotation.y = hash(cell)%57 * 0.11
		ore.add_child(crystal)
		District.contact(crystal,3.46,3.46,.028)
		ore.mined.connect(_on_mined)
		ore.depleted.connect(_on_depleted)
		deposits.append(ore)
		add_child(ore)

func _on_mined(amount: int, faction: StringName) -> void:
	if faction == &"enemy":
		commander.resources += amount
		return
	resources += amount
	field.mined += amount
	_update_counts()

func _on_depleted(ore: OreDeposit, faction: StringName) -> void:
	deposits.erase(ore)
	grid_map.set_walkable(ore.cell, true)
	if faction == &"player" and _mode == &"" and not active_site:
		_update_status("晶矿已采完")

func _spawn_units() -> void:
	if not squad.is_empty():
		var Models := preload("res://scripts/art/operator_model.gd")
		for i in mini(squad.size(),5):
			var id := int(squad[i])
			var role := Models.role_of(id)
			for profile in ROSTER + [LOGISTICS]:
				if profile.title == role:
					var member := _spawn(profile, level.points[i+1], &"player", id)
					selected_units.append(member)
					member.set_selected(true)
		return
	for i in ROSTER.size():
		var unit := _spawn(ROSTER[i], level.points[i+1], &"player")
		selected_units.append(unit)
		unit.set_selected(true)

func _spawn_enemy_units() -> void:
	if not enemy_ai_enabled:
		for cell in [Vector2i(15, 10), Vector2i(17, 12), Vector2i(20, 10), Vector2i(21, 13)]:
			_spawn(RAIDER, cell, &"enemy")
		return
	commander = EnemyCommander.new(enemy_units, facilities, deposits)
	commander.plan_patrol(level)
	var anchors := level.points.slice(8,10)
	for i in anchors.size():
		var site := _new_site(PLANS[i], &"enemy")
		if site.deploy(anchors[i]):
			enemy_sites += 1
		else:
			facilities.erase(site)
			site.queue_free()
	_spawn(EnemyCommander.WORKER, level.points[10], &"enemy")
	_spawn(RAIDER, level.points[11], &"enemy")
	_spawn(RAIDER, level.points[12], &"enemy")

func _spawn(profile: OperatorTemplate, cell: Vector2i, faction: StringName, look := 0) -> RTSCombatUnit:
	var unit := RTSCombatUnit.new()
	if look > 0:
		unit.set_meta("operator_id", look)
	var tuned := profile.duplicate() as OperatorTemplate
	if faction == &"player" and meta:
		meta.apply_training(tuned)
	unit.profile = tuned
	unit.name = profile.title + "_%d" % cell.x
	unit.faction = faction
	unit.grid_map = grid_map
	unit.airborne = profile.chassis == OperatorTemplate.Chassis.DRONE
	unit.position = grid_map.cell_to_world(cell,0.65)
	if unit.airborne:
		unit.position.y = 3.65
	unit.action_effect.connect(hud.flash)
	unit.area_effect.connect(hud.blast)
	if faction == &"enemy" and grid_map.vision:
		unit.visible = grid_map.vision.sees(&"player", unit.position, unit.airborne)
	unit.guard_when_idle = faction == &"player" and enemy_ai_enabled and profile != LOGISTICS
	if faction == &"player":
		unit.health_changed.connect(_on_player_health_changed)
		unit.defeated.connect(_on_player_defeated)
		unit.gathering_failed.connect(_update_status.bind("晶矿周围已被封锁"))
	else:
		unit.defeated.connect(_on_enemy_defeated)
		enemy_units.append(unit)
	if profile.chassis == OperatorTemplate.Chassis.INFANTRY:
		var crew := preload("res://scripts/art/crew.gd").new()
		unit.model = crew
		unit.add_child(crew)
		crew.setup(unit, meta.appearances if meta else {})
		District.contact(unit,1.51,1.26,-.621)
	elif profile.chassis in [OperatorTemplate.Chassis.TANK, OperatorTemplate.Chassis.ASSAULT]:
		var scout := profile.chassis == OperatorTemplate.Chassis.ASSAULT
		var tank := preload("res://scripts/art/scout_8x8.gd").new() if scout else preload("res://scripts/art/main_tank.gd").new()
		unit.model = tank
		unit.add_child(tank)
		tank.setup(faction == &"enemy")
		unit.defeated.connect(tank.destroy)
		District.contact(tank,2.0 if scout else 2.84,3.23 if scout else 4.16,.038)
	add_child(unit)
	if unit.airborne:
		var drone := preload("res://scripts/art/pigeon.gd").new()
		unit.model = drone
		unit.add_child(drone)
		drone.setup(unit)
	return unit

func _create_building_preview() -> void:
	building_preview = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(3.8, 0.2, 3.8)
	building_preview.mesh = mesh
	building_preview.material_override = _material(Color(0.25, 0.9, 0.55, 0.48), Color("143824"), 0.7)
	building_preview.visible = false
	add_child(building_preview)
	_update_counts()

func _on_command(command: StringName) -> void:
	if match_finished:
		return
	if command == &"build":
		_select_headquarters()
		return
	if active_site and command == &"stop":
		_facility_action(&"halt", 0)
		return
	if _mode == command:
		_command_finished("已取消指令")
		return
	_cancel_drag()
	building_preview.hide()
	_mode = command
	match command:
		&"all":
			_mode = &""
			plan = null
			_set_selected_units(_all_player_units())
		&"skill":
			var used := 0
			for unit in selected_units:
				if unit.activate_skill():
					used += 1
			_command_finished("已释放 %d 个技能" % used if used else "暂无就绪技能")
		&"stop":
			for unit in selected_units:
				unit.cancel_order()
			_command_finished("已停止行动")
		&"move":
			_update_status("选择目的地")
		&"attack":
			_attack_pointer = get_viewport().get_mouse_position()
			_update_status("攻击移动  /  强制攻击")
		&"gather":
			_update_status("选择晶矿")

func _command_finished(message: String) -> void:
	_mode = &""
	hud.attack_hover = null
	plan = null
	building_preview.hide()
	_update_status(message)

func _cancel_drag() -> void:
	_selecting = false
	hud.selection_box.hide()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
		get_viewport().set_input_as_handled()
		open_editor()
		return
	if _camera_input(event):
		get_viewport().set_input_as_handled()
		return
	if _mode == &"attack" and event is InputEventMouseMotion:
		_attack_pointer = event.position
	# Finish a map drag even when the pointer is released over the HUD.
	if not _selecting:
		return
	if event is InputEventMouseMotion:
		_update_selection_box(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_cancel_drag()
		var rect := Rect2(_selection_start, event.position - _selection_start).abs()
		if rect.size.length() > 8.0:
			_select_units_in_rect(rect)
		else:
			var ground: Variant = _screen_to_ground(event.position)
			var site := _site_at(event.position, ground)
			var unit := _find_unit_at_screen(event.position, _all_player_units())
			if site and (not unit or hud.label_at(event.position) == site):
				if site.faction == &"player":
					_select_site(site)
				else:
					_update_status("右键攻击敌方" + site.title())
			elif unit:
				_set_selected_units([unit])
			# Left click is reserved for selection. Movement is issued with RMB.

func _unhandled_input(event: InputEvent) -> void:
	if match_finished:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
			_play_level.call_deferred(level)
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_cancel_drag()
		_command_finished("已取消指令")
		return
	if event is InputEventMouseMotion and _mode == &"build":
		_update_building_preview(event.position)
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT and _mode in [&"build", &"gather", &"turrets", &"originium"]:
		_command_finished("已取消指令")
		return
	var world: Variant = _screen_to_ground(event.position)
	if world == null:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if _mode == &"attack":
			var attack_actor := _attack_target_at(event.position)
			if attack_actor:
				_issue_attack(attack_actor, true)
			else:
				_issue_move(world, true)
			return
		if _mode == &"move":
			_issue_move(world)
			return
		if active_site:
			_site_destination(world)
			return
		var enemy := _find_unit_at_screen(event.position, enemy_units)
		var site := _site_at(event.position, world)
		var ore := _ore_at(event.position)
		if site and site.faction == &"enemy" and (not enemy or hud.label_at(event.position) == site):
			_issue_attack(site)
		elif enemy:
			_issue_attack(enemy)
		elif ore:
			_issue_gather(ore)
		else:
			_issue_move(world)
	elif event.button_index == MOUSE_BUTTON_LEFT:
		match _mode:
			&"turrets", &"originium":
				field.cast_at(world)
			&"build":
				_place_building(world)
			&"attack":
				var actor := _attack_target_at(event.position)
				if actor:
					_issue_attack(actor, true)
				else:
					_issue_move(world, true)
			&"gather":
				_issue_gather(_ore_at(event.position))
			_:
				_selecting = true
				_selection_start = event.position

func _ore_at(pointer: Vector2) -> OreDeposit:
	var label := hud.label_at(pointer) as OreDeposit
	if label:
		return label
	for ore in deposits:
		if camera.unproject_position(ore.global_position).distance_to(pointer) <= 26:
			return ore
	return null

func _issue_gather(ore: OreDeposit) -> void:
	if not ore:
		_update_status("请点击橙色晶矿")
		return
	var eligible := false
	for unit in selected_units:
		if unit.profile.gather_per_second > 0:
			eligible = true
			if unit.command_gather(ore):
				_command_finished("%s采集   /   +%d 每秒" % [unit.profile.title, unit.profile.gather_per_second])
				return
	_command_finished("晶矿周围已被封锁" if eligible else "请先选中先锋或后勤")

func _process(delta: float) -> void:
	var dir := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if dir == Vector2.ZERO and get_window().has_focus() and not _pan and not _selecting and not match_finished:
		dir = _edge_vector(_edge_pointer,get_viewport().get_visible_rect().size)
	if not is_equal_approx(_view_zoom, _zoom):
		_view_zoom = lerpf(_view_zoom, _zoom, 1.0 - exp(-14.0*delta))
		if absf(_view_zoom - _zoom) < .002:
			_view_zoom = _zoom
		center_view(_focus)
		# Keep the ground point that was under the cursor fixed while zooming.
		if _zoom_ground != null:
			var now: Variant = _screen_to_plane(_zoom_anchor)
			if now != null:
				center_view(_focus + _zoom_ground - now)
	if dir != Vector2.ZERO:
		var across := camera.global_basis.x
		var toward := across.cross(Vector3.UP)
		center_view(_focus + (across*dir.x+toward*dir.y) * delta * _view_zoom * 32.0)
	if field.support:
		var aiming := _mode in [&"turrets",&"originium"] and not match_finished
		field.support.aim(_mode,_screen_to_ground(get_viewport().get_mouse_position()) if aiming else null)
	if _mode == &"build":
		_update_building_preview(get_viewport().get_mouse_position())
	if _mode == &"attack":
		hud.attack_hover = _attack_target_at(_attack_pointer)
	else:
		hud.attack_hover = null

## Use the visible model or its label for forced attacks. The wider selection
## radius would turn a ground command beside a friendly into friendly fire.
func _attack_target_at(pointer: Vector2) -> RTSDamageable:
	var label: Node3D = hud.label_at(pointer)
	if label is RTSDamageable and label.is_alive():
		return label
	if label:
		return null
	var origin := camera.project_ray_origin(pointer)
	var direction := camera.project_ray_normal(pointer)
	var nearest: RTSDamageable
	var best := INF
	for actor in get_children():
		# Temporary support installations provide sight, but aren't force-attack targets.
		if not (actor is RTSCombatUnit or actor is RTSFacility) or not actor.is_alive() or not actor.visible:
			continue
		var model: Node3D = actor.model
		var parts := [model.frame] if model is RTSCombatUnit.Pigeon else model.get_children()
		for part in parts:
			if not part is MeshInstance3D or not part.visible:
				continue
			var bounds: AABB = part.global_transform * part.get_aabb()
			var hit: Variant = bounds.intersects_ray(origin, direction)
			if hit != null and origin.distance_squared_to(hit) < best:
				best = origin.distance_squared_to(hit)
				nearest = actor
	if nearest:
		return nearest
	# A freshly deployed base can still be unfolding over its reserved cells.
	var ground: Variant = _screen_to_ground(pointer)
	if ground != null:
		for site in facilities:
			if site.visible and not site.mobile and site.footprint().has_point(grid_map.world_to_cell(ground)):
				return site
	return null

func _issue_attack(actor: RTSDamageable, explicit_attack := false) -> void:
	if selected_units.is_empty():
		_command_finished("请先选择单位")
		return
	var assigned := 0
	for unit in selected_units:
		if unit.set_target(actor, explicit_attack):
			assigned += 1
	if assigned == 0:
		_command_finished("所选单位无法攻击该目标")
	elif actor.faction == &"player":
		var title: String = actor.title() if actor is RTSFacility else actor.profile.title
		_command_finished("强制攻击己方  /  " + title)
	elif selected_units.all(func(unit): return unit.profile.effect == OperatorTemplate.Effect.HEAL):
		_command_finished("随队支援  /  自动治疗")
	else:
		var title: String = actor.title() if actor is RTSFacility else actor.profile.title
		_command_finished("集火敌方  /  " + title)

func _find_unit_at_screen(screen_position: Vector2, units: Array[RTSCombatUnit]) -> RTSCombatUnit:
	var label := hud.label_at(screen_position) as RTSCombatUnit
	if label and label in units and label.is_alive():
		return label
	var closest: RTSCombatUnit
	var closest_distance := 26.0
	for unit in units:
		if not is_instance_valid(unit) or not unit.is_alive() or not unit.visible:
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
		if node is RTSCombatUnit and node.faction == &"player" and node.is_alive():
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
	active_site = null
	hud.show_facility(null, PLANS)
	for unit in selected_units:
		if is_instance_valid(unit):
			unit.set_selected(false)
	selected_units.clear()
	for unit in units:
		if is_instance_valid(unit) and unit.is_alive():
			selected_units.append(unit)
			unit.set_selected(true)
	_update_selection_ui()
	_update_status("已选中 %d 个单位。" % selected_units.size())

func _issue_move(world: Vector3, aggressive := false) -> void:
	if selected_units.is_empty():
		_command_finished("请先选择单位")
		return
	var center := grid_map.world_to_cell(world)
	if not grid_map.is_inside(center):
		_update_status("请点击地图内的地面")
		return
	var frame := Engine.get_physics_frames()
	var order := RTSCombatUnit.Order.ADVANCE if aggressive else RTSCombatUnit.Order.MOVE
	# Ignore small hand jitter only during a burst of repeated squad commands.
	if selected_units.size() > 1 and _last_group == selected_units and aggressive == _last_aggressive \
			and _last_revision == grid_map.revision and frame-_last_command_frame <= 10 \
			and _last_center.distance_squared_to(world) < 0.81 \
			and selected_units.all(func(u): return u.order == order or (u.order == RTSCombatUnit.Order.IDLE and u.flat_distance(u.destination) < 0.15)):
		_last_command_frame = frame
		_command_finished("已下达攻击移动" if aggressive else "已下达移动指令")
		return
	var slots := RTSFormation.arrange(selected_units,world,_all_player_units())
	var accepted := PackedVector3Array()
	for unit: RTSCombatUnit in slots:
		if unit.command_move(slots[unit],aggressive):
			accepted.append(unit.destination)
	var sent := accepted.size()
	_last_group.clear()
	if sent == selected_units.size():
		_last_group.assign(selected_units)
	_last_command_frame = frame
	_last_center = world
	_last_aggressive = aggressive
	_last_revision = grid_map.revision
	if sent == 0:
		_update_status("无法到达该区域")
		return
	hud.show_destinations(accepted,aggressive)
	if sent < selected_units.size():
		_command_finished("%d / %d 个单位可达" % [sent,selected_units.size()])
	else:
		_command_finished("已下达攻击移动" if aggressive else "已下达移动指令")

func _new_site(blueprint: RTSBuildingDefinition, faction: StringName = &"player") -> RTSFacility:
	var site := RTSFacility.new()
	site.faction = faction
	site.definition = blueprint
	if faction == &"enemy":
		site.definition = blueprint.duplicate()
		site.definition.accent = Color("ff5545")
	elif meta and meta.rank_of("armor") > 0:
		site.definition = blueprint.duplicate()
		site.definition.max_health += 50*meta.rank_of("armor")
	site.grid_map = grid_map
	site.defeated.connect(_on_site_destroyed)
	add_child(site)
	facilities.append(site)
	return site

func _on_site_destroyed(site: RTSFacility) -> void:
	facilities.erase(site)
	if not site.mobile:
		grid_map.set_occupied(site.definition.footprint, site.anchor, false)
		if site.faction == &"enemy":
			enemy_sites -= 1
		else:
			placed_buildings -= 1
	site.jobs.clear()
	if site == headquarters:
		headquarters = null
		hud.disable_headquarters()
	if active_site == site:
		_command_finished("")
		_set_selected_units([])
	_update_counts()
	if _mode == &"" and not active_site:
		_update_status(("敌方" if site.faction == &"enemy" else "己方") + site.title() + "已被摧毁")

func _select_headquarters() -> void:
	if headquarters:
		_select_site(headquarters)
	else:
		_update_status("基地已被摧毁")

func _site_at(pointer: Vector2, ground: Variant) -> RTSFacility:
	var label := hud.label_at(pointer) as RTSFacility
	if label:
		return label
	for site in facilities:
		if not site.visible:
			continue
		if not site.mobile and ground != null and site.footprint().has_point(grid_map.world_to_cell(ground)):
			return site
		if site.mobile and site.model:
			var hull := site.model.get_node_or_null("Landship") as MeshInstance3D
			if hull:
				var bounds: AABB = hull.global_transform * hull.get_aabb()
				if bounds.intersects_ray(camera.project_ray_origin(pointer),camera.project_ray_normal(pointer)) != null:
					return site
		var center := camera.unproject_position(site.global_position + Vector3.UP)
		if center.distance_to(pointer) < 27:
			return site
	return null

func _select_site(site: RTSFacility) -> void:
	if site.faction != &"player":
		return
	_cancel_drag()
	for unit in selected_units:
		unit.set_selected(false)
	selected_units.clear()
	_update_selection_ui()
	active_site = site
	hud.show_facility(site, PLANS)
	if site.mobile:
		_command_finished("按 D 原地展开基地")
	elif site == headquarters:
		_command_finished("数字键 1 – 8 快速选择")
	else:
		_command_finished("点击生产   /   右键设置集结点")

func _site_destination(world: Vector3) -> void:
	var cell := grid_map.world_to_cell(world)
	if not grid_map.is_walkable(cell) or grid_map.is_occupied(cell):
		_update_status("请选择空地")
		return
	if active_site.mobile:
		if grid_map.find_path(active_site.position, world).is_empty():
			_update_status("基地车无法到达")
			return
		active_site.move_to(world)
		_update_status("停车后按 D 展开")
	elif active_site != headquarters:
		active_site.rally_point = world
		_update_status("已设置出厂集结点")

func _facility_action(action: StringName, index: int) -> void:
	if match_finished or not active_site:
		return
	match action:
		&"troops":
			_on_command(&"all")
		&"home":
			_select_headquarters()
		&"halt":
			if active_site.mobile:
				active_site.stop()
				_command_finished("基地车停止移动")
		&"deploy":
			if active_site == headquarters:
				_toggle_base()
		&"choose":
			if active_site.mobile or index < 0:
				return
			if active_site == headquarters:
				if index < PLANS.size() and resources >= PLANS[index].cost:
					plan = PLANS[index]
					_mode = &"build"
					_update_building_preview(get_viewport().get_mouse_position())
					_update_status("%s   /   左键放置，右键取消" % plan.display_name)
			elif index < active_site.definition.products.size():
				var product := active_site.definition.products[index]
				if lungmen_coins < product.cost:
					_update_status("龙门币不足   /   需要 %d" % product.cost)
				elif grid_map.population(&"player") + product.population > _operator_capacity():
					_update_status("人口不足   /   需要 %d 人口" % product.population)
				elif active_site.enqueue(product):
					lungmen_coins -= product.cost
					_update_counts()
					_update_status("%s 入队   /   消耗 %d 龙门币" % [product.title, product.cost])
				else:
					_update_status("生产队列已满")
		&"convert":
			if active_site.definition.category != &"trade":
				return
			var ore_cost := maxi(active_site.definition.originium_conversion_rate, 10)
			var coin_gain := maxi(active_site.definition.lmd_conversion_rate, 50) * active_site.level
			if resources < ore_cost:
				_update_status("原石不足   /   需要 %d" % ore_cost)
			else:
				resources -= ore_cost
				lungmen_coins += coin_gain
				_update_counts()
				_update_status("贸易完成   /   原石 -%d   龙门币 +%d" % [ore_cost, coin_gain])
		&"manufacture":
			if active_site.definition.category != &"manufactory":
				return
			var coin_cost := maxi(active_site.definition.lmd_conversion_rate, 20)
			var research_gain := maxi(active_site.definition.research_bonus, 1) * active_site.level
			if lungmen_coins < coin_cost:
				_update_status("龙门币不足   /   需要 %d" % coin_cost)
			else:
				lungmen_coins -= coin_cost
				research_points += research_gain
				_update_counts()
				_update_status("制造完成   /   研发点 +%d" % research_gain)
		&"upgrade":
			var upgrade_cost := 60 * active_site.level
			if active_site.level >= active_site.definition.max_level:
				_update_status("设施已达到最高等级")
			elif lungmen_coins < upgrade_cost:
				_update_status("升级需要 %d 龙门币" % upgrade_cost)
			elif active_site.upgrade():
				lungmen_coins -= upgrade_cost
				_update_counts()
				_update_status("%s 升级至 Lv.%d" % [active_site.title(), active_site.level])
		&"refund":
			var refund := active_site.cancel_last()
			if refund > 0:
				lungmen_coins += refund
				_update_counts()
				_update_status("已撤销末单   /   龙门币 +%d" % refund)

func _toggle_base() -> void:
	if headquarters.mobile:
		var anchor := grid_map.world_to_cell(headquarters.position) - Vector2i(2, 2)
		if headquarters.is_moving():
			_update_status("行驶中，请先停车或等待到达")
			return
		if not RTSFacility.can_build(grid_map, anchor, BASE) or not headquarters.deploy(anchor):
			_update_status("无法展开，请移到 4 × 4 空地")
			return
		placed_buildings += 1
	else:
		headquarters.pack()
		placed_buildings -= 1
	_update_counts()
	_select_site(headquarters)

func _update_building_preview(screen_position: Vector2) -> void:
	var world: Variant = _screen_to_ground(screen_position)
	if world == null or not plan:
		building_preview.hide()
		return
	var cell := grid_map.world_to_cell(world)
	var size := plan.footprint
	building_preview.visible = grid_map.is_inside(cell)
	building_preview.position = (grid_map.cell_to_world(cell) + grid_map.cell_to_world(cell + size - Vector2i.ONE)) * 0.5 + Vector3.UP * 0.15
	building_preview.mesh.size = Vector3(size.x * grid_map.cell_size - 0.1, 0.25, size.y * grid_map.cell_size - 0.1)
	var valid := RTSFacility.can_build(grid_map, cell, plan)
	building_preview.material_override.albedo_color = Color("45f5a188") if valid else Color("ff403590")

func _place_building(world: Vector3) -> void:
	if not plan or not headquarters or headquarters.mobile or resources < plan.cost:
		_command_finished("请先展开基地并确认资源")
		return
	var cell := grid_map.world_to_cell(world)
	if not RTSFacility.can_build(grid_map, cell, plan):
		_update_status("此处无法建造，请另选空地")
		return
	var site := _new_site(plan)
	if not site.deploy(cell):
		facilities.erase(site)
		site.queue_free()
		return
	resources -= plan.cost
	placed_buildings += 1
	_update_counts()
	_select_site(site)

func _physics_process(delta: float) -> void:
	if match_finished:
		return
	if commander:
		_vision_timer -= delta
		if _vision_timer <= 0:
			_vision_timer = 0.1
			grid_map.vision.refresh(get_children())
			_update_counts()
		var players := _all_player_units()
		var defeated := players.is_empty() and not headquarters and placed_buildings == 0
		var won := not defeated and field.won(delta,players,enemy_sites == 0 and enemy_units.is_empty())
		match_finished = won or defeated
		if not match_finished:
			commander.update(delta, headquarters, players)
		hud.show_intel(commander, enemy_sites, won, defeated)
		if mission >= 0:
			hud._objective.text = ("任务完成" if won else "作战失败") if match_finished else meta.Campaign.TITLES[mission]
		if match_finished:
			if not _reward_claimed and meta:
				_reward_claimed = true
				var reward: Dictionary = meta.complete_battle(won, enemy_defeated_total, mission)
				hud.show_battle_result(reward, won)
				if meta.save_error: hud.show_meta_feedback(meta.save_error)
			_cancel_drag()
			_command_finished("战斗结束   /   按 R 重开")
			for actor in get_children():
				if actor is RTSUnitAgent:
					actor.set_physics_process(false)
			spacing.set_physics_process(false)
			hud.set_process_unhandled_key_input(false)
			hud.mouse_filter = Control.MOUSE_FILTER_STOP
			return
	for site in facilities:
		# A packed landship keeps its queue but cannot release anyone until it deploys again.
		if site.mobile or not site.advance(delta):
			continue
		var taken := {}
		for unit: RTSCombatUnit in get_tree().get_nodes_in_group(&"combat_units"):
			taken[grid_map.world_to_cell(unit.global_position)] = true
		if headquarters and headquarters.mobile:
			taken[grid_map.world_to_cell(headquarters.global_position)] = true
		var cell := site.exit_cell(taken)
		if not grid_map.is_inside(cell):
			continue
		var product := site.finish_job()
		var unit := _spawn(product, cell, site.faction)
		if site.faction == &"enemy":
			_update_counts()
		if grid_map.is_inside(site.rally):
			unit.command_move(site.rally_point)
		if active_site == site:
			_update_status("%s 已出厂   /   右键设置集结点" % product.title)

func _on_enemy_defeated(unit: RTSCombatUnit) -> void:
	if commander:
		commander.forget(unit)
		enemy_units.erase(unit)
	enemy_defeated_total += 1
	resources += 15
	_update_counts()
	if _mode == &"" and not active_site:
		_update_status("消灭敌军   /   资源 +15")

func _on_player_health_changed(_unit: RTSCombatUnit) -> void:
	_update_selection_ui()

func _on_player_defeated(unit: RTSCombatUnit) -> void:
	_update_counts()
	selected_units.erase(unit)
	_update_selection_ui()
	if selected_units.is_empty() and not active_site:
		_command_finished("请重新选择单位")
	elif _mode == &"" and not active_site:
		_update_status("己方%s已阵亡" % unit.profile.title)

func _operator_capacity() -> int:
	var capacity := 12
	for site in facilities:
		if site.faction == &"player" and site.definition.category == &"dormitory":
			capacity += site.definition.operator_capacity * site.level
	return mini(capacity, grid_map.player_limit)

func _update_counts() -> void:
	var visible_enemies := 0
	for enemy in enemy_units:
		if is_instance_valid(enemy) and enemy.is_alive() and enemy.visible:
			visible_enemies += 1
	hud.set_counts(resources, lungmen_coins, research_points, placed_buildings, visible_enemies, grid_map.population(&"player"), _operator_capacity())

func _living_enemy_count() -> int:
	var count := 0
	for enemy in enemy_units:
		if is_instance_valid(enemy) and enemy.is_alive():
			count += 1
	return count

func _screen_to_ground(screen_position: Vector2):
	var hit: Variant = _screen_to_plane(screen_position)
	if grid_map.terrain and hit != null:
		return grid_map.terrain.pick(camera.project_ray_origin(screen_position),camera.project_ray_normal(screen_position),hit)
	return hit

func _screen_to_plane(screen_position: Vector2):
	var ray_origin := camera.project_ray_origin(screen_position)
	var ray_direction := camera.project_ray_normal(screen_position)
	if abs(ray_direction.y) < 0.001:
		return null
	var distance := -ray_origin.y / ray_direction.y
	if distance < 0.0:
		return null
	return ray_origin + ray_direction * distance

func _update_status(message: String) -> void:
	var hint := DEFAULT_HINT
	match _mode:
		&"move": hint = "右键点击地面移动   /   左键继续选择"
		&"attack": hint = "点空地推进，点己方会造成伤害"
		&"gather": hint = "点橙色晶矿   /   右键取消"
		&"build": hint = "左键放置   /   右键取消"
		&"turrets", &"originium": hint = "左键确认落点   /   右键或 Esc 取消"
	hud.set_status(_mode, message, hint)

func _meta_action(action: StringName) -> void:
	if action == &"bridge":
		field.return_home("map" if mission >= 0 else "home")
		return
	if action == &"crew":
		field.return_home("crew")
		return
	if not meta or selected_units.is_empty():
		_update_status("请先选择一名干员")
		return
	var title := selected_units[0].profile.title
	var success: bool = meta.upgrade_operator(title) if action == &"operator" else meta.upgrade_operator_skill(title)
	hud.show_meta_feedback("%s %s" % [title, "升级完成" if success else "材料不足"])

func _update_selection_box(pointer: Vector2) -> void:
	var rect := Rect2(_selection_start, pointer - _selection_start).abs()
	hud.selection_box.position = rect.position
	hud.selection_box.size = rect.size
	hud.selection_box.visible = rect.size.length() > 8.0

func _update_selection_ui() -> void:
	var health_total := 0.0
	var max_health_total := 0.0
	for unit in selected_units:
		if is_instance_valid(unit):
			health_total += unit.health
			max_health_total += unit.max_health
	hud.set_squad(selected_units.size(), health_total, max_health_total)

func _material(color: Color, emission: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = roughness
	if emission != Color("000000"):
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = 0.35
	return material
