extends Control

signal command_requested(command: StringName)
signal facility_action(action: StringName, index: int)
signal meta_action(action: StringName)

var _dock: PanelContainer
var _base_dock: PanelContainer
var _actions: HBoxContainer
var _base_name: Label
var _base_info: Label
var _base_hint: Label
var _bar: ProgressBar
var _active: RTSFacility
var _facilities: Array[RTSFacility]
var _money := 0
var _lmd := 0
var _research := 0
var _free_population := 0
var vision: RTSVision
var _skill: Label
var _details: Label
var _blasts: Array[Dictionary] = []

const ICONS := preload("res://assets/ui/commands.svg")
const FACILITIES := preload("res://assets/ui/outposts.png")
const CYAN := Color("7fdaff")
const AMBER := Color("ffba59")
const RED := Color("ff796e")
const TEXT := Color("eff5f8")
const MUTED := Color("a4b7c4")
const COMMANDS := [&"all", &"move", &"attack", &"stop", &"build", &"gather", &"skill"]
const KEYS := [KEY_F, KEY_M, KEY_A, KEY_S, KEY_B, KEY_G, KEY_Q]
const TITLES := ["全选", "移动", "攻击", "停止", "基地", "采集", "技能"]
const COLORS := [TEXT, CYAN, RED, TEXT, AMBER, AMBER, CYAN]

var attack_hover: RTSDamageable
var selection_box := Panel.new()
var _buttons: Dictionary[StringName, Button] = {}
var _counts: Array[Label] = []
var _objective: Label
var _intel: Label
var _wave: Label
var _intel_panel: PanelContainer
var _squad: Label
var _hp: Label
var _meter: ProgressBar
var _state: Label
var _hint: Label
var _deposits: Array[OreDeposit]
var _flashes: Array[Dictionary] = []
var _nameplates: Dictionary[Node3D, Rect2] = {}
var _camera: Camera3D
var _selected: Array[RTSCombatUnit]
var _avatar_row: HBoxContainer
var _queue_row: HBoxContainer
var _queue_signature := ""
var _result_panel: PanelContainer
var _result_title: Label
var _result_body: Label
var _meta_feedback: Label

func _ready() -> void:
	selection_box.mouse_filter = MOUSE_FILTER_IGNORE
	selection_box.add_theme_stylebox_override("panel", _style(Color("5cdeef25"), CYAN))
	selection_box.hide()
	add_child(selection_box)
	_build_header()
	_build_dock()
	_build_base_dock()
	_build_result_panel()

func track_units(camera: Camera3D, selected: Array[RTSCombatUnit], ores: Array[OreDeposit], facilities: Array[RTSFacility]) -> void:
	_camera = camera
	_selected = selected
	_deposits = ores
	_facilities = facilities

func flash(start: Vector3, end: Vector3, color: Color) -> void:
	if vision and not vision.sees(&"player", start):
		return
	_flashes.append({"start": start, "end": end, "color": color, "time": 0.22})

func blast(center: Vector3, radius: float, color: Color) -> void:
	if not vision or vision.sees(&"player", center):
		_blasts.append({"center": center, "radius": radius, "color": color, "time": 0.32})

var destinations := PackedVector3Array()
var destination_time := 0.0
var destination_color := CYAN

func show_destinations(points: PackedVector3Array, aggressive: bool) -> void:
	destinations = points
	destination_time = 0.85
	destination_color = RED if aggressive else CYAN

func _process(delta: float) -> void:
	destination_time = maxf(0,destination_time-delta)
	for i in range(_blasts.size() - 1, -1, -1):
		_blasts[i].time -= delta
		if _blasts[i].time <= 0:
			_blasts.remove_at(i)
	if not _active:
		_refresh_skills()
	for i in range(_flashes.size() - 1, -1, -1):
		_flashes[i].time -= delta
		if _flashes[i].time <= 0:
			_flashes.remove_at(i)

	if _active:
		_refresh_production()
	queue_redraw()

func _draw() -> void:
	if destination_time > 0:
		var tint := Color(destination_color,minf(1.0,destination_time*3.0))
		for point in destinations:
			if not _camera.is_position_in_frustum(point):
				continue
			var mark := _camera.unproject_position(point)
			draw_circle(mark,2.0,tint)
			draw_circle(mark,5.0+12.0*pow(destination_time/0.85,4),tint,false,1.7,true)
	for fx in _blasts:
		var ring := PackedVector2Array()
		for i in 33:
			var angle := i * TAU / 32.0
			ring.append(_camera.unproject_position(fx.center + Vector3(cos(angle), 0, sin(angle)) * fx.radius))
		draw_polyline(ring, Color(fx.color, fx.time / 0.32), 2.5, true)
	for fx in _flashes:
		var tint: Color = fx.color
		tint.a = fx.time / 0.22
		var start := _camera.unproject_position(fx.start)
		var end := _camera.unproject_position(fx.end)
		draw_line(start, end, tint, 3, true)
		draw_circle(end, 6, tint)
	# Lay out short labels around the silhouettes, keeping nearby units selectable.
	_nameplates.clear()
	var occupied: Array[Rect2] = []
	var actors: Array[RTSCombatUnit] = []
	for unit: RTSCombatUnit in get_tree().get_nodes_in_group(&"combat_units"):
		if not unit.is_alive() or not unit.visible or not _camera.is_position_in_frustum(unit.global_position):
			continue
		var center := _camera.unproject_position(unit.global_position)
		var head := _camera.unproject_position(unit.global_position+Vector3.UP*1.3)
		occupied.append(Rect2(head-Vector2(14,8),Vector2(28,center.y-head.y+23)))
		actors.append(unit)
	for site in _facilities:
		if not site.visible or _camera.is_position_behind(site.global_position):
			continue
		var height := 1.65 if site.mobile else 2.6
		if site.model and site.model is IndustrialModels:
			var shell := site.model.get_node_or_null(NodePath(site.definition.building_id)) as MeshInstance3D
			if shell:
				height = shell.get_aabb().end.y
		var top := _camera.unproject_position(site.global_position + Vector3.UP * height)
		var center := _camera.unproject_position(site.global_position)
		var color := RED if site.faction == &"enemy" else CYAN
		if site == _active:
			var extent := Vector2(site.definition.footprint) * site.grid_map.cell_size * 0.5
			var origin := site.global_position
			var outline_color := CYAN
			if site.mobile:
				var cell := site.grid_map.world_to_cell(origin)
				origin = site.grid_map.cell_to_world(cell)
				var valid := RTSFacility.can_build(site.grid_map, cell - Vector2i.ONE, site.definition)
				outline_color = RED if not valid else AMBER if site.is_moving() else CYAN
			var outline := PackedVector2Array()
			for corner in [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1), Vector2(-1,-1)]:
				outline.append(_camera.unproject_position(origin + Vector3(corner.x * extent.x, 0.12, corner.y * extent.y)))
			draw_polyline(outline, outline_color, 2.0, true)
			if site.grid_map.is_inside(site.rally) and not _camera.is_position_behind(site.rally_point):
				var flag := _camera.unproject_position(site.rally_point)
				draw_dashed_line(center, flag, CYAN, 1.8, 7)
				draw_circle(flag, 6, CYAN, false, 2)
		var label := ("敌方" if site.faction == &"enemy" else "") + site.title()
		if not site.jobs.is_empty():
			if site.faction == &"enemy":
				label += " · " + site.jobs[0].title
			else:
				label += " ×%d" % site.jobs.size()
		var width := label.length() * 14 + 14
		var at := top - Vector2(0, 21)
		var rect := Rect2(at - Vector2(width * 0.5, 9), Vector2(width, 18))
		_nameplates[site] = rect
		occupied.append(rect)
		_tag(at, label, color, width)
		if site.health < site.max_health:
			var hp_pos := rect.position + Vector2(0, -5)
			draw_rect(Rect2(hp_pos, Vector2(width, 4)), Color("0c1621"))
			draw_rect(Rect2(hp_pos, Vector2(width * site.health / site.max_health, 4)), RED)
		if not site.jobs.is_empty():
			draw_rect(Rect2(rect.position + Vector2(0,19), Vector2(width, 4)), Color("0c1621"))
			draw_rect(Rect2(rect.position + Vector2(0,19), Vector2(width * site.progress(), 4)), color)
	for ore in _deposits:
		if not _camera.is_position_in_frustum(ore.global_position):
			continue
		var pos := _camera.unproject_position(ore.global_position)
		var surveyed := not vision or vision.sees(&"player", ore.global_position)
		_place_tag(ore, pos, "晶矿 %d" % ore.remaining if surveyed else "晶矿", AMBER if surveyed else MUTED, 66, occupied)
	for unit in actors:
		var selected := unit in _selected
		var pos := _camera.unproject_position(unit.global_position)
		var hostile := unit.faction == &"enemy"
		var tint := RED if hostile else (TEXT if selected else MUTED)
		var label := unit.profile.title
		if unit.has_meta("operator_id"):
			label = preload("res://scripts/art/operator_model.gd").NAMES[unit.get_meta("operator_id")]
		if unit.blocked_by:
			label += " · 被阻挡"
		elif not hostile and unit.skill_left > 0:
			label += " ◆"
		elif hostile and unit.order == RTSCombatUnit.Order.GATHER:
			label = "采矿"
		_place_tag(unit, pos, label, tint, 10 + 13 * label.length(), occupied)
		_draw_health(unit, RED if hostile else (CYAN if selected else MUTED))
		if unit.order == RTSCombatUnit.Order.GATHER and is_instance_valid(unit.deposit):
			var base := pos + Vector2(-16, 16)
			draw_rect(Rect2(base, Vector2(32, 5)), Color("101820"))
			draw_rect(Rect2(base, Vector2(unit.gather_progress * 32, 5)), AMBER)

	if is_instance_valid(attack_hover) and attack_hover.is_alive() and attack_hover.visible:
		var point := _camera.unproject_position(attack_hover.global_position)
		var friendly := attack_hover.faction == &"player"
		draw_arc(point, 21, 0, TAU, 32, RED, 2, true)
		if friendly:
			_tag(point + Vector2(0, 32), "强制攻击己方", RED, 94)

func label_at(pointer: Vector2) -> Node3D:
	for actor in _nameplates:
		if is_instance_valid(actor) and actor.visible and _nameplates[actor].has_point(pointer):
			return actor
	return null

func _place_tag(actor: Node3D, pos: Vector2, caption: String, tint: Color, width: int, occupied: Array[Rect2]) -> void:
	var above := Vector2(0,-35)
	if actor is RTSCombatUnit:
		var head := _camera.unproject_position(actor.global_position+Vector3.UP*1.3)
		above.y = minf(above.y,head.y-pos.y-20.0)
	for offset in [above, Vector2(-40, -35), Vector2(40, -35), Vector2(0, -56),
			Vector2(-40, -56), Vector2(40, -56), Vector2(-40, 22), Vector2(40, 22), Vector2(0, 38),
			Vector2(-65,0),Vector2(65,0),Vector2(0,-74)]:
		var center: Vector2 = pos + offset
		var rect := Rect2(center - Vector2(width * 0.5, 9), Vector2(width, 18))
		if occupied.any(func(other): return rect.intersects(other)):
			continue
		occupied.append(rect)
		_nameplates[actor] = rect
		if offset != above:
			draw_line(center, pos, Color(tint, 0.55), 1.0, true)
		_tag(center, caption, tint, width)
		return

func _tag(center: Vector2, caption: String, tint: Color, width: int) -> void:
	var pos := center.round() - Vector2(width * 0.5, 9)
	draw_rect(Rect2(pos, Vector2(width, 18)), Color("071322eb"))
	draw_rect(Rect2(pos, Vector2(2, 18)), tint)
	draw_string(ThemeDB.fallback_font, pos + Vector2(0, 14), caption, HORIZONTAL_ALIGNMENT_CENTER, width, 13, tint)

func _draw_health(unit: RTSCombatUnit, tint: Color) -> void:
	var head := unit.global_position + Vector3.UP * 1.3
	if _camera.is_position_behind(head):
		return
	var pos := _camera.unproject_position(head).round() - Vector2(14, 8)
	draw_rect(Rect2(pos, Vector2(28, 6)), Color("101820"))
	draw_rect(Rect2(pos + Vector2.ONE, Vector2(26 * unit.health / unit.max_health, 4)), tint)

	if unit.windup_left > 0:
		draw_rect(Rect2(pos + Vector2(0, 6), Vector2(28 * (1 - unit.windup_left / unit.profile.windup), 2)), AMBER)
	elif unit in _selected and unit.profile.skill != OperatorTemplate.Skill.NONE:
		var fill := unit.skill_left / unit.profile.skill_seconds if unit.skill_left > 0 else unit.sp / unit.profile.sp_cost
		draw_rect(Rect2(pos + Vector2(0, 6), Vector2(28 * fill, 2)), AMBER if unit.skill_ready() else CYAN)

func _build_header() -> void:
	var objective := _panel(Control.PRESET_TOP_LEFT, Rect2(16, 12, 266, 60))
	var mission := _row(objective, 10)
	mission.alignment = BoxContainer.ALIGNMENT_CENTER
	_icon(mission, 9, 36, CYAN)
	var title := VBoxContainer.new()
	mission.add_child(title)
	title.add_theme_constant_override("separation", 0)
	_label(title, "OP. 01    /    作战目标", 12, CYAN)
	_objective = _label(title, "消灭全部敌军", 18)

	_intel_panel = _panel(Control.PRESET_TOP_LEFT, Rect2(288, 12, 257, 60))
	var report := _row(_intel_panel, 9)
	report.alignment = BoxContainer.ALIGNMENT_CENTER
	_icon(report, 8, 26, RED)
	var column := _column(report, 195)
	column.add_theme_constant_override("separation", 0)
	_wave = _label(column, "", 15, RED)
	_intel = _label(column, "", 12, MUTED)
	_intel_panel.hide()

	var stats := _panel(Control.PRESET_TOP_RIGHT, Rect2(-725, 12, 709, 60))
	var row := _row(stats, 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for index in 6:
		if index > 0:
			_divider(row, 30)
		var tint: Color = [AMBER, Color("ffcf72"), CYAN, TEXT, RED, CYAN][index]
		_icon(row, [6, 4, 9, 5, 7, 0][index], 23, tint)
		var stat := _column(row, 60 if index != 5 else 78)
		stat.add_theme_constant_override("separation", 0)
		_label(stat, ["原石", "龙门币", "研发点", "建筑", "可见敌军", "人口"][index], 11, MUTED)
		_counts.append(_label(stat, "00", 17, tint))

func _build_dock() -> void:
	_dock = _panel(Control.PRESET_BOTTOM_WIDE, Rect2(224, -106, -240, 92))
	_details = _label(self, "", 12, TEXT)
	_details.clip_text = true
	_details.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_details.offset_left = 224
	_details.offset_top = -136
	_details.offset_right = -16
	_details.offset_bottom = -108
	_details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_details.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_details.add_theme_stylebox_override("normal", _style(Color("0c1c31ef")))
	_details.hide()
	var row := _row(_dock, 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_icon(row, 5, 42, CYAN)
	var squad := _column(row, 175)
	squad.add_theme_constant_override("separation", 3)
	_squad = _label(squad, "", 15)
	_hp = _label(squad, "", 11, MUTED)
	_avatar_row = _row(squad, 3)
	_meter = ProgressBar.new()
	_meter.show_percentage = false
	_meter.custom_minimum_size.y = 5
	_meter.add_theme_stylebox_override("background", _style(Color("30444d")))
	_meter.add_theme_stylebox_override("fill", _style(CYAN))
	squad.add_child(_meter)
	_divider(row, 54)
	var info := _column(row, 214)
	_state = _label(info, "", 14, CYAN)
	_hint = _label(info, "", 11, MUTED)
	_skill = _label(info, "", 11, AMBER)
	var orders := _row(row, 7)
	orders.size_flags_vertical = SIZE_SHRINK_CENTER
	for i in COMMANDS.size():
		var button := Button.new()
		button.name = COMMANDS[i]
		button.custom_minimum_size = Vector2(63, 67)
		button.focus_mode = FOCUS_NONE
		button.toggle_mode = true
		button.add_theme_stylebox_override("normal", _style(Color("172d47"), Color("345271")))
		button.add_theme_stylebox_override("hover", _style(Color("234e76"), COLORS[i]))
		button.add_theme_stylebox_override("pressed", _style(Color("275783"), COLORS[i]))
		button.add_theme_stylebox_override("hover_pressed", _style(Color("275783"), COLORS[i]))
		button.pressed.connect(command_requested.emit.bind(COMMANDS[i]))
		orders.add_child(button)
		_buttons[COMMANDS[i]] = button
		var icon := _icon(button, [0, 1, 2, 3, 4, 6, 9][i], 22, COLORS[i])
		icon.position = Vector2(20, 11)
		var caption := _label(button, TITLES[i], 13)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.position = Vector2(0, 39)
		caption.size.x = 63
		_label(button, OS.get_keycode_string(KEYS[i]), 11, MUTED).position = Vector2(6, 2)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and not event.is_command_or_control_pressed():
		if _active and _active.mobile and event.keycode == KEY_S:
			facility_action.emit(&"halt", 0)
			get_viewport().set_input_as_handled()
			return
		if _active and event.keycode == KEY_D and _active.definition.building_id == &"hq":
			facility_action.emit(&"deploy", 0)
			get_viewport().set_input_as_handled()
			return
		if _active and event.keycode >= KEY_1 and event.keycode <= KEY_9:
			facility_action.emit(&"choose", event.keycode - KEY_1)
			get_viewport().set_input_as_handled()
			return
		var index := KEYS.find(event.keycode)
		if index >= 0 and not _buttons[COMMANDS[index]].disabled:
			command_requested.emit(COMMANDS[index])
			get_viewport().set_input_as_handled()

func set_status(mode: StringName, message: String, hint: String) -> void:
	for key in _buttons:
		_buttons[key].set_pressed_no_signal(key == mode)
	if _active:
		_base_hint.text = message
	_state.text = message
	_state.add_theme_color_override("font_color", RED if mode == &"attack" else AMBER if mode in [&"build", &"gather", &"skill"] else CYAN)
	_hint.text = hint

func set_counts(resources: int, lmd: int, research: int, buildings: int, enemies: int, population: int, limit: int) -> void:
	_free_population = limit - population
	_money = resources
	_lmd = lmd
	_research = research
	_counts[0].text = str(resources)
	_counts[1].text = str(lmd)
	_counts[2].text = str(research)
	_counts[3].text = "%02d" % buildings
	_counts[4].text = "%02d" % enemies
	_counts[5].text = "%d/%d" % [population, limit]
	if not _intel_panel.visible:
		_objective.text = "消灭全部敌军" if enemies else "区域已肃清"

func show_intel(ai: EnemyCommander, sites: int, won: bool, defeated: bool) -> void:
	_intel_panel.show()
	_objective.text = "摧毁敌方设施，歼灭敌军"
	if won or defeated:
		_objective.text = "区域已肃清" if won else "我方已全灭"
		_wave.text = "作战胜利" if won else "作战失败"
		_intel.text = "按 R 重新挑战"
		return
	var seconds := ceili(ai.next_attack)
	if ai.wave > 0 and ai.next_attack > EnemyCommander.WAVE_INTERVAL - 5:
		_wave.text = "警报   /   第 %d 波敌军出动" % ai.wave
	elif seconds > 0 and (ai.has_reserves() or sites > 0):
		_wave.text = "敌军集结   /   第 %d 波   %02d 秒" % [ai.wave + 1, seconds]
	else:
		_wave.text = "敌情   /   已出动 %d 波" % ai.wave
	_intel.text = "剩余目标设施  %d   /   共享视野" % sites


func _refresh_skills() -> void:
	var ready := 0
	var total := 0
	var active := 0
	for unit in _selected:
		if unit.profile.skill == OperatorTemplate.Skill.NONE:
			continue
		total += 1
		ready += int(unit.skill_ready())
		active += int(unit.skill_left > 0)
	_disable(&"skill", ready == 0)
	_skill.text = "技能就绪  %d / %d    生效中  %d" % [ready, total, active] if total else ""
	_details.visible = _selected.size() == 1
	if _details.visible:
		var unit := _selected[0]
		var p := unit.profile
		var aim := "治疗" if p.effect == OperatorTemplate.Effect.HEAL else ("对地空" if p.can_attack_air else "对地")
		var layer := "空中" if unit.airborne else ("高地" if unit.grid_map.high(unit.grid_map.world_to_cell(unit.global_position)) else "低地")
		_details.text = layer + "    %s    半径 %.2f    阻挡 %d/%d    视野 %.1f    转向 %d°/秒    前摇 %.2fs    溅射 %.1f    人口 %d    回复 %.1f/秒    穿甲 %d" % [
			aim, p.collision_radius, unit.holding.size(), unit.block_limit(), p.sight_range, p.turn_degrees,
			p.windup, p.splash_radius, p.population, p.regen_per_second, p.armor_penetration]
		if total:
			var status := "%.1fs" % unit.skill_left if active else "SP %d/%d" % [int(unit.sp), p.sp_cost]
			_skill.text = "%s  %s" % [OperatorTemplate.SKILL_NAMES[p.skill], status]
			_details.text += "    Q  " + OperatorTemplate.SKILL_INFO[p.skill]

func set_squad(count: int, hp: float, capacity: float) -> void:
	_squad.text = "作战小队   × %d" % count if count else "未选择单位"
	if count == 1:
		var profile := _selected[0].profile
		_squad.text = "%s  /  %s" % [profile.title, profile.specialty]
	_hp.text = "生命    %d / %d" % [roundi(hp), roundi(capacity)]
	_meter.max_value = maxf(capacity, 1.0)
	_meter.value = hp
	for child in _avatar_row.get_children():
		_avatar_row.remove_child(child)
		child.queue_free()
	for unit in _selected:
		if _selected.size() > 8 and _avatar_row.get_child_count() >= 7:
			_avatar_row.add_child(_avatar_chip("+", MUTED))
			break
		var chip := _avatar_chip(unit.profile.title, unit.profile.color)
		_avatar_row.add_child(chip)
	_disable(&"move", count == 0)
	_disable(&"stop", count == 0)
	_disable(&"attack", count == 0)
	_disable(&"gather", not _selected.any(func(u): return u.profile.gather_per_second > 0))

func _avatar_chip(caption: String, tint: Color) -> Label:
	var chip := Label.new()
	chip.text = caption.left(1)
	chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.custom_minimum_size = Vector2(20, 20)
	chip.tooltip_text = caption
	chip.add_theme_font_size_override("font_size", 11)
	chip.add_theme_color_override("font_color", tint)
	chip.add_theme_stylebox_override("normal", _style(Color("15232ddd"), tint))
	return chip

func disable_headquarters() -> void:
	_disable(&"build", true)

func _disable(key: StringName, value: bool) -> void:
	_buttons[key].disabled = value
	_buttons[key].modulate.a = 0.45 if value else 1.0

func _style(fill: Color, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1 if border.a else 0)
	style.set_corner_radius_all(0)
	return style

func _panel(anchor: Control.LayoutPreset, rect: Rect2) -> PanelContainer:
	var panel := PanelContainer.new()
	add_child(panel)
	panel.set_anchors_preset(anchor)
	panel.offset_left = rect.position.x
	panel.offset_top = rect.position.y
	panel.offset_right = rect.end.x
	panel.offset_bottom = rect.end.y
	var background := _style(Color("091729f2"), Color("375270"))
	background.border_width_top = 2
	background.shadow_color = Color("030b195c")
	background.shadow_size = 4
	panel.add_theme_stylebox_override("panel", background)
	return panel

func _row(parent: Node, gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row

func _column(parent: Node, width: int) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.custom_minimum_size.x = width
	col.add_theme_constant_override("separation", 6)
	parent.add_child(col)
	return col

func _divider(parent: Node, height: int) -> void:
	var line := ColorRect.new()
	line.color = Color("426184")
	line.custom_minimum_size = Vector2(1, height)
	line.size_flags_vertical = SIZE_SHRINK_CENTER
	parent.add_child(line)

func _label(parent: Node, caption: String, font_size: int, tint := TEXT) -> Label:
	var label := Label.new()
	label.text = caption
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label

func _icon(parent: Node, index: int, side: int, tint: Color, atlas := ICONS) -> TextureRect:
	var view := TextureRect.new()
	var icon := AtlasTexture.new()
	icon.atlas = atlas
	var cell := atlas.get_height()
	icon.region = Rect2(cell * index, 0, cell, cell)
	view.texture = icon
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.custom_minimum_size = Vector2(side, side)
	view.size_flags_vertical = SIZE_SHRINK_CENTER
	view.modulate = tint
	view.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(view)
	return view

func _build_base_dock() -> void:
	_base_dock = _panel(Control.PRESET_BOTTOM_WIDE, Rect2(224, -106, -240, 92))
	_base_dock.hide()
	var row := _row(_base_dock, 9)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var info := _column(row, 166)
	info.add_theme_constant_override("separation", 2)
	_base_name = _label(info, "", 14, CYAN)
	_base_info = _label(info, "", 11)
	_queue_row = _row(info, 3)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 4
	_bar.add_theme_stylebox_override("background", _style(Color("30444d")))
	_bar.add_theme_stylebox_override("fill", _style(CYAN))
	info.add_child(_bar)
	_base_hint = _label(info, "", 10, AMBER)
	_base_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_divider(row, 66)
	_actions = _row(row, 4)
	_actions.size_flags_vertical = SIZE_SHRINK_CENTER

func _choice(caption: String, detail: String, action: StringName, index: int, tint: Color, cost := 0, width := 80) -> void:
	var button := Button.new()
	var plan := action == &"choose" and _active.definition.building_id == &"hq" and not _active.mobile
	button.custom_minimum_size = Vector2(width, 74)
	if plan:
		var symbol := _icon(button, index, 37, Color.WHITE, FACILITIES)
		symbol.position = Vector2((width-37)*.5, 0)
		_label(button, str(index+1), 11, MUTED).position = Vector2(5,2)
	button.focus_mode = FOCUS_NONE
	button.add_theme_stylebox_override("normal", _style(Color("172d47"), Color("345271")))
	button.add_theme_stylebox_override("hover", _style(Color("234e76"), tint))
	button.add_theme_stylebox_override("pressed", _style(Color("275783"), tint))
	button.add_theme_stylebox_override("disabled", _style(Color("17222e")))
	button.set_meta("cost", cost)
	button.set_meta("currency", &"originium")
	button.set_meta("action", action)
	button.pressed.connect(facility_action.emit.bind(action, index))
	_actions.add_child(button)
	var title := _label(button, caption, 12 if plan else 13, TEXT if plan else tint)
	title.position = Vector2(0, 34 if plan else 13)
	title.size.x = width
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var line := _label(button, detail, 11 if plan else 10, AMBER if plan else MUTED)
	line.position = Vector2(0, 51 if plan else 42)
	line.size.x = width
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func show_facility(site: RTSFacility, plans: Array[RTSBuildingDefinition]) -> void:
	_details.hide()
	_active = site
	_dock.visible = not site
	_base_dock.visible = site != null
	for child in _actions.get_children():
		_actions.remove_child(child)
		child.queue_free()
	if not site:
		return
	_base_name.text = site.title()
	_base_name.add_theme_color_override("font_color", CYAN)
	_bar.visible = not site.definition.products.is_empty()
	if site.mobile:
		_base_info.text = "右键移动   /   需要 4 × 4 空地"
		_choice("展开基地", "D   ·   免费", &"deploy", 0, AMBER, 0, 160)
		_choice("停止", "S", &"halt", 0, TEXT, 0, 110)
	elif site.definition.building_id == &"hq":
		_base_info.text = "选择建筑后左键放置"
		for i in plans.size():
			var plan := plans[i]
			_choice(plan.display_name, "%d · %d×%d" % [plan.cost, plan.footprint.x, plan.footprint.y], &"choose", i, plan.accent, plan.cost, 83)
		_choice("收起基地", "D", &"deploy", 0, TEXT, 0, 67)
	elif site.definition.category == &"trade":
		_choice("原石换币", "10 原石 → 50 龙门币", &"convert", 0, site.definition.accent, 10, 190)
		_choice("升级", "60 龙门币", &"upgrade", 0, CYAN, 60, 120)
		_actions.get_child(-1).set_meta("currency", &"lmd")
	elif site.definition.category == &"manufactory":
		_choice("制造研发", "20 龙门币 → 1 研发点", &"manufacture", 0, site.definition.accent, 20, 190)
		_actions.get_child(-1).set_meta("currency", &"lmd")
		_choice("升级", "60 龙门币", &"upgrade", 0, CYAN, 60, 120)
		_actions.get_child(-1).set_meta("currency", &"lmd")
	elif site.definition.category in [&"power", &"dormitory"]:
		var detail := "+%d 电力" % site.definition.power_output if site.definition.category == &"power" else "+%d 干员容量" % site.definition.operator_capacity
		_choice(detail, "升级   /   60 龙门币", &"upgrade", 0, site.definition.accent, 60, 200)
		_actions.get_child(-1).set_meta("currency", &"lmd")
	else:
		for i in site.definition.products.size():
			var product := site.definition.products[i]
			var w := 79 if site.definition.products.size() > 3 else 132
			_choice("%d %s" % [i+1, product.title], "%d币 / %ds / %d人" % [product.cost, product.production_seconds, product.population], &"choose", i, product.color, product.cost, w)
			_actions.get_child(-1).set_meta("population", product.population)
			_actions.get_child(-1).set_meta("currency", &"lmd")
		_choice("撤单", "退还末单", &"refund", 0, RED, 0, 58)
		_actions.get_child(-1).set_meta("currency", &"lmd")
		if site.definition.max_level > 1:
			_choice("升级", "60 龙门币", &"upgrade", 0, CYAN, 60, 67)
			_actions.get_child(-1).set_meta("currency", &"lmd")
		_choice("基地", "B", &"home", 0, AMBER, 0, 49)
	_choice("部队", "F", &"troops", 0, CYAN, 0, 54)
	_refresh_production()

func _refresh_production() -> void:
	_base_name.text = "%s   %d / %d" % [_active.title(), ceili(_active.health), _active.max_health]
	var jobs := _active.jobs
	var signature := "|".join(jobs.map(func(job): return job.title))
	if signature != _queue_signature:
		_queue_signature = signature
		for child in _queue_row.get_children():
			child.queue_free()
		for job in jobs:
			var chip := _avatar_chip(job.title, job.color)
			chip.modulate.a = 0.55 if job != jobs[0] else 1.0
			_queue_row.add_child(chip)
	if _bar.visible:
		_bar.value = 100 * _active.progress()
		if jobs.is_empty():
			_base_info.text = "空闲   /   费用 · 时间 · 人口"
		elif _active.progress() >= 1:
			_base_info.text = "出口受阻   /   请移开单位"
		else:
			_base_info.text = "%s   %.1fs   /   队列 %d/%d" % [jobs[0].title, jobs[0].production_seconds - _active.elapsed, jobs.size(), RTSFacility.LIMIT]
		var list := PackedStringArray()
		for job in jobs:
			list.append(job.title)
		_base_info.tooltip_text = " → ".join(list)
		_base_info.mouse_filter = MOUSE_FILTER_STOP
	for button in _actions.get_children():
		var action: StringName = button.get_meta("action")
		var funds := _money if button.get_meta("currency", &"originium") == &"originium" else _lmd
		var disabled: bool = funds < button.get_meta("cost") or (action == &"refund" and jobs.is_empty()) or (action == &"choose" and jobs.size() >= RTSFacility.LIMIT)
		if action == &"upgrade" and _active.level >= _active.definition.max_level:
			disabled = true
		if button.get_meta("population", 0) > _free_population:
			disabled = true
			button.tooltip_text = "人口不足"
		else:
			button.tooltip_text = ""
		if action == &"home" and _buttons[&"build"].disabled:
			disabled = true
		button.disabled = disabled
		button.modulate.a = 0.44 if disabled else 1.0

func _build_result_panel() -> void:
	_result_panel = _panel(Control.PRESET_CENTER, Rect2(-300, -160, 600, 320))
	_result_panel.hide()
	var column := _column(_result_panel, 540)
	_result_title = _label(column, "", 25, AMBER)
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_body = _label(column, "", 15, TEXT)
	_result_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_body.custom_minimum_size.y = 110
	var actions := _row(column, 10)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	for id in [&"crew", &"bridge"]:
		var button := Button.new()
		button.text = "干员养成" if id == &"crew" else "返回局外"
		button.custom_minimum_size = Vector2(194,46)
		button.pressed.connect(meta_action.emit.bind(id))
		actions.add_child(button)
	_meta_feedback = _label(column, "", 13, CYAN)
	_meta_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func show_battle_result(reward: Dictionary, won: bool) -> void:
	_result_panel.show()
	_result_panel.modulate.a = 0.0
	_result_panel.scale = Vector2(0.88, 0.88)
	_result_title.text = "作战胜利 · 局外结算" if won else "作战失败 · 局外结算"
	if reward.first:
		_result_title.text = "首次通关   /   任务完成"
	_result_body.text = "指挥官 Lv.%d    ·    经验 +%d    ·    技能点 %d\n" % [reward.level,reward.xp,reward.skill_points]
	_result_body.text += "源石芯片 +%d     作战记录 +%d     技巧概要 +%d\n" % [reward.ori_chip,reward.combat_record,reward.skill_book]
	_result_body.text += "龙门币 +%d     精密零件 +%d" % [reward.lmd,reward.parts]
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_result_panel, "modulate:a", 1.0, 0.35)
	tween.tween_property(_result_panel, "scale", Vector2.ONE, 0.45)

func show_meta_feedback(message: String) -> void:
	if _meta_feedback:
		_meta_feedback.text = message
