extends Node

const Campaign := preload("res://scripts/meta/campaign.gd")
var game
var meta
var mission := -1
var mined := 0
var held := 0.0
var nearby := 0
var cooldowns := {}
var commands := {}
const GroundSupport := preload("res://scripts/meta/ground_support.gd")
var support: GroundSupport
var boosts := {}
var boost_left := 0.0
var progress: Label
var alert: Label
var exit_button: Button
var last_wave := 0
const LOGISTICS_COST := 15
var logistics_button: Button
var _idle := {}
var _scan := 0.0

func setup(world) -> void:
	game = world
	mission = game.mission
	meta = game.meta
	var ui: CanvasLayer = game.get_node("Interface")
	exit_button = _button(ui,"返回舰桥",Vector2(168,84))
	exit_button.pressed.connect(_ask_exit)
	if mission >= 0:
		progress = _label(ui, Vector2(290,84), Color("9be3ff"))
		if mission == 5:
			var marker := MeshInstance3D.new()
			var ring := TorusMesh.new()
			ring.inner_radius = 7.88
			ring.outer_radius = 8.0
			marker.mesh = ring
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Color("66d6ff")
			marker.material_override = mat
			game.add_child(marker)
			marker.position.y = .16
	alert = _label(ui, Vector2(290,120), Color("ffb778"))
	alert.hide()
	logistics_button = _button(ui,"派出后勤   L",Vector2(16,125))
	logistics_button.tooltip_text = "消耗 %d 原石，从展开的基地出发，自动采集最近的晶矿" % LOGISTICS_COST
	logistics_button.pressed.connect(summon_logistics)
	for id in meta.SKILLS:
		if meta.rank_of(id) > 0 and meta.SKILLS[id][2] > 0:
			var button := _button(ui,meta.SKILLS[id][0],Vector2(16,162+commands.size()*37))
			button.tooltip_text = meta.SKILLS[id][1]
			button.pressed.connect(activate.bind(id))
			commands[id] = button
			if id in meta.GROUND_SKILLS and not support:
				support = GroundSupport.new()
				game.add_child(support)
				support.setup(game)

func _button(ui: CanvasLayer, title: String, pos: Vector2) -> Button:
	var button := Button.new()
	button.text = title
	button.position = pos
	button.custom_minimum_size = Vector2(112,30)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size",13)
	button.add_theme_stylebox_override("normal",game.hud._style(Color("0e2238ed"), Color("44678a")))
	ui.add_child(button)
	return button

func _label(ui: CanvasLayer, pos: Vector2, tint: Color) -> Label:
	var label: Label = game.hud._label(ui,"",14,tint)
	label.position = pos
	label.add_theme_stylebox_override("normal",game.hud._style(Color("071626eb")))
	return label

func _ask_exit() -> void:
	if game.match_finished:
		return_home()
		return
	var prompt := ConfirmationDialog.new()
	prompt.title = "撤离战场"
	prompt.dialog_text = "撤离将放弃本次作战，不结算奖励。返回舰桥？"
	prompt.ok_button_text = "撤离"
	prompt.cancel_button_text = "继续作战"
	prompt.process_mode = Node.PROCESS_MODE_ALWAYS
	game.add_child(prompt)
	prompt.confirmed.connect(return_home)
	prompt.canceled.connect(func():
		game.process_mode = Node.PROCESS_MODE_INHERIT
		prompt.queue_free())
	game._cancel_drag()
	game.process_mode = Node.PROCESS_MODE_DISABLED
	prompt.popup_centered()

func return_home(page := "home") -> void:
	meta.return_page = page
	get_tree().change_scene_to_file("res://scenes/bridge.tscn")

func won(delta: float, players: Array, eliminated: bool) -> bool:
	if mission < 0:
		return eliminated
	var done := false
	var status := ""
	match mission:
		0:
			done = game.facilities.any(func(f): return f.faction == &"player" and f.definition.building_id == &"barracks")
		1:
			status = "采集 %d / 60" % mined
			done = mined >= 60
		2:
			status = "第 %d 波  ·  击破 %d / 6" % [game.commander.wave, game.enemy_defeated_total]
			done = eliminated or (game.commander.wave >= 2 and game.enemy_defeated_total >= 6)
		3:
			done = game.enemy_sites < 2
		4:
			done = eliminated
		5:
			nearby = 0
			for unit in players:
				if unit.is_alive() and not unit.airborne and unit.profile.chassis == OperatorTemplate.Chassis.INFANTRY and unit.flat_distance(Vector3.ZERO) <= 8:
					nearby += 1
			held = held+delta if nearby >= 3 else 0.0
			status = "到位 %d 人  ·  %d / 30 秒" % [nearby,int(held)]
			done = held >= 30
	progress.text = "   CC-%02d   /   %s    %s   " % [mission+1,Campaign.ORDERS[mission],status]
	return done

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.keycode == KEY_L and game and not game.match_finished:
		get_viewport().set_input_as_handled()
		summon_logistics()

## Queue one logistics operator at the deployed base. Returns false with a status message on refusal.
func summon_logistics() -> bool:
	var hq: RTSFacility = game.headquarters
	if not hq:
		game._update_status("基地已被摧毁，无法派出后勤")
		return false
	if hq.mobile:
		game._update_status("先展开基地（B → D），再派出后勤")
		return false
	if game.resources < LOGISTICS_COST:
		game._update_status("原石不足   /   派出后勤需要 %d" % LOGISTICS_COST)
		return false
	if game.grid_map.population(&"player") + game.LOGISTICS.population > game._operator_capacity():
		game._update_status("人口不足，请建造宿舍")
		return false
	if hq.jobs.size() >= RTSFacility.LIMIT:
		game._update_status("基地出发队列已满")
		return false
	hq.jobs.append(game.LOGISTICS)
	game.resources -= LOGISTICS_COST
	game._update_counts()
	game._update_status("后勤出发准备   /   原石 -%d" % LOGISTICS_COST)
	return true

## Idle logistics operators walk to the nearest crystal they can reach.
func _auto_gather(delta: float) -> void:
	_scan -= delta
	if _scan > 0:
		return
	_scan = .5
	for unit: RTSCombatUnit in game._all_player_units():
		if unit.profile.title != game.LOGISTICS.title:
			continue
		if unit.order != RTSCombatUnit.Order.IDLE or unit.is_moving():
			_idle.erase(unit)
			continue
		# A short pause lets a player-issued move finish before the operator returns to work.
		_idle[unit] = _idle.get(unit,0.0) + .5
		if _idle[unit] < 1.5:
			continue
		var options: Array = game.deposits.filter(func(o): return is_instance_valid(o) and o.remaining > 0)
		options.sort_custom(func(a,b): return unit.flat_distance(a.global_position) < unit.flat_distance(b.global_position))
		for ore in options.slice(0,4):
			if unit.command_gather(ore):
				_idle.erase(unit)
				break

func _physics_process(delta: float) -> void:
	if not game or game.match_finished:
		return
	_auto_gather(delta)
	if game.headquarters:
		var waiting: int = game.headquarters.jobs.count(game.LOGISTICS)
		logistics_button.text = "派出后勤   L" if waiting == 0 else "后勤出发 ×%d" % waiting
	if game.commander and game.commander.wave > last_wave:
		last_wave = game.commander.wave
		alert.text = "   警报   //   第 %d 波敌军正在推进   " % last_wave
		alert.show()
		alert.modulate.a = 1
		create_tween().tween_property(alert,"modulate:a",0.0,1.0).set_delay(3)
	if boost_left > 0:
		boost_left -= delta
		if boost_left <= 0:
			for u in boosts:
				if is_instance_valid(u):
					u.attack_interval = boosts[u].x
					u.move_speed = boosts[u].y
			boosts.clear()
	for id in cooldowns.keys():
		cooldowns[id] -= delta
		var button: Button = commands[id]
		button.text = "%s %ds" % [meta.SKILLS[id][0],ceili(cooldowns[id])]
		if cooldowns[id] <= 0:
			button.disabled = false
			button.text = meta.SKILLS[id][0]
			cooldowns.erase(id)

func activate(id: String) -> void:
	if not commands.has(id) or cooldowns.has(id) or game.match_finished or not game.can_process():
		return
	if id in meta.GROUND_SKILLS:
		game._cancel_drag()
		if game._mode == StringName(id):
			game._command_finished("已取消指令")
			return
		game.plan = null
		game.building_preview.hide()
		game._mode = StringName(id)
		game._update_status(meta.SKILLS[id][0]+"   /   选择落点")
		return
	var rank: int = meta.rank_of(id)
	var players: Array = game._all_player_units()
	match id:
		"supply": game.resources += 20*rank
		"aid":
			if not players.any(func(u): return u.health < u.max_health):
				game._update_status("当前没有伤员")
				return
			for u in players:
				u._heal(u.max_health*.18*rank)
				game.hud.blast(u.position,1.3,Color("65edba"))
		"strike":
			var seen: Array = game.enemy_units.filter(func(u): return u.visible and u.is_alive() and u.visible_to(&"player"))
			if seen.is_empty():
				game._update_status("视野内没有敌军")
				return
			var target: Vector3 = seen[0].position
			game.hud.blast(target,5,Color("ff8254"))
			for u in seen:
				if u.flat_distance(target) <= 5:
					u.take_damage(65*rank,OperatorTemplate.Effect.ARTS)
		"focus":
			if players.is_empty(): return
			for u in players:
				boosts[u] = Vector2(u.attack_interval,u.move_speed)
				u.move_speed *= 1.0+.15*rank
				u.attack_interval /= 1.0+.15*rank
			boost_left = 10
		"reinforce":
			if not _reinforce(rank):
				game._update_status("需要已展开的基地、人口和空出口")
				return
	_begin_cooldown(id)

func cast_at(point: Vector3) -> void:
	var id := String(game._mode)
	if not support or not commands.has(id) or cooldowns.has(id) or game.match_finished or not game.can_process(): return
	if support.deploy(id,point):
		game._command_finished("")
		_begin_cooldown(id)

func _begin_cooldown(id: String) -> void:
	cooldowns[id] = float(meta.SKILLS[id][2])
	commands[id].disabled = true
	game._update_counts()
	game._update_status("已发动 · "+meta.SKILLS[id][0])

func _reinforce(count: int) -> bool:
	var hq: RTSFacility = game.headquarters
	if not hq or hq.mobile: return false
	var grid: RTSGridMap = game.grid_map
	var profile: OperatorTemplate = game.ROSTER[1]
	var taken := {}
	for u in get_tree().get_nodes_in_group(&"combat_units"):
		taken[grid.world_to_cell(u.position)] = true
	var sent := 0
	for i in count:
		if grid.population(&"player")+profile.population > game._operator_capacity(): break
		var cell := hq.exit_cell(taken)
		if not grid.is_inside(cell): break
		taken[cell] = true
		game._spawn(profile,cell,&"player")
		sent += 1
	return sent > 0
