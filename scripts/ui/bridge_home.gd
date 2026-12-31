extends Control

## Navigation common to the bridge and every production room. UI coordinates
## share the bridge's 1280 x 720 design frame, including the table hotspot.
const GLYPHS := preload("res://assets/ui/bridge/ship_nav.svg")
const WHITE := Color("fafafa")
const GRAY := Color("c4c7c8")
const AMBER := Color("ffe459")
const BAR := Color("222426ba")
const BORDER := Color("ffffff39")
const TABS := {"armory":["装备库","ARMORY"], "crew":["干员档案","PERSONNEL"], "command":["指挥官","COMMAND"], "home":["舰桥","BRIDGE"], "base":["基建","LANDSHIP"], "free":["自由作战","SKIRMISH"]}
const ROOMS := {"home":["舰桥","BRIDGE"], "armory":["装备库","ARMORY"], "ship":["全舰","OVERVIEW"], "dorm":["宿舍","DORMITORY"], "power":["发电站","POWER"], "manufacture":["制造站","WORKSHOP"], "trade":["贸易中心","TRADE"]}
const TOP := [["终端","TERMINAL","F8","map"],["菜单","MENU","F10","menu"],["消息日志","LOG","F11","log"],["帮助","HELP","F12","help"]]
var hub
var meta
var home: bool
var overlay: Control
var modal_id := ""
var clock: Label
var ready_dot: ColorRect
var info_panel: Control
var fold: Button
var claim: Button
var progress_bars: Array[ColorRect] = []
var equipment: Control
var last_second := -1
var table: Button
var door: Button
var station: Button
var label_map: Button
var access: Button
var top_edge: ColorRect
var bottom_edge: ColorRect

func setup(owner_ui) -> void:
	hub = owner_ui
	meta = hub.meta
	home = hub.page == "home"
	name = "CommandDeck"
	size = hub.VIEW
	mouse_filter = MOUSE_FILTER_IGNORE
	top_edge = _line(self,Rect2(),Color("090b0dec"))
	bottom_edge = _line(self,Rect2(),Color("090b0dec"))
	get_viewport().size_changed.connect(_edges)
	_edges()
	_shade(0,115,false)
	_shade(510,210,true)
	_top_bar()
	if home:
		_bridge()
	elif hub.area == "armory":
		_text(self,25,669,"装备库    /    04",14,WHITE,true)
		_text(self,26,689,"ARMORY   ·   R&D",10,GRAY)
	else:
		if hub.area == "power":
			equipment = preload("res://scripts/ui/power_labels.gd").new()
			add_child(equipment)
			equipment.setup(hub.stage.bridge_scene)
		_production()
		_panel_state()
	_bottom_bar()
	_refresh()

func _edges() -> void:
	# Extend the gradients beyond the safe area on taller screens.
	var pad: Vector2 = hub.ui.position / hub.ui.scale
	for edge in [top_edge,bottom_edge]:
		edge.size = Vector2(size.x + 2.*pad.x, pad.y)
	top_edge.position = -pad
	bottom_edge.position = Vector2(-pad.x,size.y)

func _shade(y: int, height: int, bottom: bool) -> void:
	var gradient := Gradient.new()
	var dark := Color("090b0dec")
	var light := Color("090b0d00")
	gradient.colors = PackedColorArray([light,dark] if bottom else [dark,light])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill_to = Vector2.DOWN
	var shade := TextureRect.new()
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.texture = tex
	shade.position.y = y
	shade.size = Vector2(6400,height)
	shade.position.x = -2560
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)

func _draw() -> void:
	if not home: return
	for label in [label_map,access]:
		var p: Vector2 = label.position+Vector2(-3,14)
		draw_polyline([p+Vector2(25,-35),p+Vector2(0,-25),p],AMBER,1.3,true)
		draw_line(p,p+Vector2(6,6),AMBER,3,true)

func _project(point: Vector3) -> Vector2:
	var pixel: Vector2 = hub.stage.bridge_scene.lens.unproject_position(point)
	return get_global_transform_with_canvas().affine_inverse()*pixel

func _anchors() -> void:
	var chart: Node3D = hub.stage.bridge_scene.table
	var center := _project(chart.to_global(Vector3(0,1.55,0)))
	var width := _project(chart.to_global(Vector3(1.37,1.18,0))).x-_project(chart.to_global(Vector3(-1.37,1.18,0))).x
	table.size = Vector2(width,width*.43)
	table.position = center-table.size*.5
	label_map.position = _project(chart.to_global(Vector3(-.99,.94,.94))).clamp(Vector2(32,390),Vector2(630,573))+Vector2(-13,27)
	var hatch := _project(Vector3(-3.79,1.62,-.38))
	door.size = Vector2(193,298)
	door.position = hatch-door.size*.5
	access.position = (hatch+Vector2(-16,78)).clamp(Vector2(30,230),Vector2(310,527))
	station.position = _project(Vector3(2.06,1.46,-.64))-station.size*.5
	queue_redraw()

func _text(parent: Control,x: float,y: float,value: String,px := 14,color := WHITE,strong := false) -> Label:
	var label: Label = hub._text(parent,x,y,value,px,color,0,strong)
	label.add_theme_color_override("font_shadow_color",Color("060708bd"))
	label.add_theme_constant_override("shadow_offset_y",1)
	label.add_theme_constant_override("shadow_offset_x",0)
	return label

func _line(parent: Control, rect: Rect2, tint: Color) -> ColorRect:
	var line := ColorRect.new()
	line.color = tint
	line.position = rect.position
	line.size = rect.size
	line.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(line)
	return line

func _style(fill: Color, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1 if edge.a else 0)
	return style

func _hit(parent: Control, id: String, rect: Rect2, callback: Callable, fill := Color.TRANSPARENT, focus := Color("ffffff1c")) -> Button:
	var button := Button.new()
	button.name = id
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal",_style(fill))
	button.add_theme_stylebox_override("hover",_style(fill.blend(focus),BORDER))
	button.add_theme_stylebox_override("pressed",_style(Color("161819bc"),AMBER))
	button.pressed.connect(callback,CONNECT_DEFERRED)
	parent.add_child(button)
	return button

func _icon(parent: Control,index: int,x: int,y: int,side := 23) -> void:
	var tex := AtlasTexture.new()
	tex.atlas = GLYPHS
	tex.region = Rect2(index*64,0,64,64)
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture = tex
	image.size = Vector2.ONE*side
	image.position = Vector2(x,y)
	image.modulate = Color("e8eaebd8")
	image.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(image)

func _number(amount: int) -> String:
	var digits := str(amount)
	var i := digits.length()-3
	while i>0:
		digits = digits.insert(i,",")
		i -= 3
	return digits

func _top_bar() -> void:
	_line(self,Rect2(0,0,1280,46),Color("191b1d50"))
	for i in TOP.size():
		var item: Array = TOP[i]
		var button := _hit(self,item[1],Rect2(28+i*166,0,165,46),_route.bind(item[3]))
		button.accessibility_name = item[0]
		_icon(button,i,13,11,24)
		_text(button,44,5,item[0],14,WHITE)
		_text(button,44,25,item[1],9,GRAY)
		_text(button,125,17,"[ %s ]"%item[2],11,GRAY)
		_line(button,Rect2(164,7,1,32),Color("ffffff24"))
	var funds := _hit(self,"Credits",Rect2(1044,0,221,46),_route.bind("store"))
	_icon(funds,4,7,13,21)
	_text(funds,34,6,"龙门币",14)
	_text(funds,34,25,"LMD",10,GRAY)
	var value := _text(funds,81,8,_number(meta.materials.lmd),20)
	value.size.x = 124
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if value.text.length()>9: value.add_theme_font_size_override("font_size",15)

func _bridge() -> void:
	var holo: Node3D = hub.stage.bridge_scene.emitter
	table = _hit(self,"ChartTable",Rect2(318,298,377,187),_route.bind("map"))
	table.add_theme_stylebox_override("hover",StyleBoxEmpty.new())
	table.add_theme_stylebox_override("pressed",StyleBoxEmpty.new())
	table.accessibility_name = "打开战役地图"
	table.mouse_entered.connect(func(): holo.focused = true)
	table.mouse_exited.connect(func(): holo.focused = false)
	label_map = _hit(self,"Map",Rect2(277,562,108,48),_route.bind("map"))
	_text(label_map,10,5,"地图",17,WHITE,true)
	_text(label_map,10,28,"MAP",11,GRAY)
	access = _hit(self,"Access",Rect2(129,358,106,51),_route.bind("base"),Color("1517186e"))
	_text(access,10,4,"舰内基建",15,WHITE,true)
	_text(access,10,27,"FACILITIES",10,GRAY)
	door = _hit(self,"Door",Rect2(32,171,123,184),_route.bind("base"))
	door.add_theme_stylebox_override("hover",StyleBoxEmpty.new())
	door.accessibility_name = "舰内基建"
	station = _hit(self,"Console",Rect2(813,238,135,191),_route.bind("command"))
	station.add_theme_stylebox_override("hover",StyleBoxEmpty.new())
	station.tooltip_text = "指挥官专精"
	_text(self,24,669,"罗德岛   /   指挥舰桥     01",13)
	_text(self,25,689,"RHODES ISLAND    ·    COMMAND DECK",10,GRAY)
	var squad := _hit(self,"Personnel",Rect2(1178,666,83,37),_route.bind("crew"),BAR)
	_icon(squad,5,12,7,22)
	_text(squad,42,6,"%02d"%meta.squad.size(),17)
	squad.tooltip_text = "上次出战人数 · 查看干员"

func _bottom_bar() -> void:
	var tabs := TABS if home else ROOMS
	var width := 128 if home else 122
	var start := (1280-tabs.size()*width)*.5
	var i := 0
	var current: String = "home" if home else hub.area
	_line(self,Rect2(start-18,657,width*tabs.size()+36,1),BORDER)
	for id in tabs:
		var active: bool = id==current
		var rect := Rect2(start+i*width,658,width-2,49)
		var callback: Callable = _route.bind(id) if home or id=="home" else hub._room.bind(id)
		var tab := _hit(self,"Deck_"+id,rect,callback,Color("f6f7f727") if active else Color("262729ad"))
		tab.accessibility_name = tabs[id][0]
		for j in 2:
			var title := _text(tab,0,6 if j==0 else 28,tabs[id][j],16 if j==0 else 10,WHITE if j==0 else GRAY,j==0)
			title.size.x = width-2
			title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_line(tab,Rect2(0,47,width-2 if active else 23,2),AMBER if active else Color("e3e3df98"))
		if home and id=="base":
			ready_dot = _line(tab,Rect2(width-17,10,5,5),AMBER)
		i+=1

func _production() -> void:
	var id: String = hub.area
	var panel := Control.new()
	info_panel = panel
	fold = _hit(self,"Fold",Rect2(928,108,310,36),_fold_panel,BAR)
	fold.text = "收起生产面板    ›"
	fold.add_theme_font_size_override("font_size",14)
	panel.position = Vector2(928,150)
	panel.size = Vector2(310,437)
	add_child(panel)
	if id == "manufacture":
		_fabrication(panel)
		return
	_line(panel,Rect2(0,0,310,437),Color("131619d9"))
	_line(panel,Rect2(0,0,310,1),BORDER)
	_line(panel,Rect2(0,0,41,3),AMBER)
	_text(panel,23,19,"%02d     /     %s"%[meta.AREAS.keys().find(id)+1,ROOMS[id][1]],12,GRAY)
	_text(panel,22,39,meta.AREAS[id],25,WHITE,true)
	if id!="ship": _text(panel,232,43,"Lv. %02d"%meta.room_level(id),16,AMBER)
	_text(panel,23,87,"电力负载",14,GRAY)
	_text(panel,221,86,"%02d / %02d"%[meta.power_used(),meta.capacity()],15)
	var step: float = 264.0/meta.capacity()
	for i in meta.capacity(): _line(panel,Rect2(23+step*i,115,step-3,4),AMBER if i<meta.power_used() else Color("ffffff30"))
	if id=="ship":
		_text(panel,23,137,"全舰产出     /     每 10 分钟",13,GRAY)
		var y := 167
		for key in meta.PRODUCTS:
			_text(panel,23,y,meta.ITEMS[meta.PRODUCTS[key]],15)
			var count := _text(panel,109,y,"+ %s"%_number(meta.output(key)),15)
			count.size.x = 66
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			if not ROOMS.has(key):
				var lv: int = meta.room_level(key)
				var control := _hit(panel,"Line_"+key,Rect2(190,y-1,98,24),_confirm_line.bind(key),Color("ffffff20"))
				control.text = "Lv.%d   升级"%lv if lv<3 else "Lv.3   已满级"
				control.add_theme_font_size_override("font_size",13)
				control.disabled = lv>=3
			y+=26
	else:
		var product := "电力上限   +5 / 级" if id=="power" else "%s    +%d / 10 分钟"%[meta.ITEMS[meta.PRODUCTS[id]],meta.output(id)]
		_text(panel,23,145,product,16)
		var capped: bool = meta.room_level(id)>=3
		if not capped:
			_text(panel,23,184,"升级消耗",13,GRAY)
			_text(panel,23,208,hub._items(meta.room_cost(id)),14)
		var upgrade := _hit(panel,"Upgrade",Rect2(22,248,266,40),hub._upgrade,Color("ffffff1b"))
		upgrade.text = "已满级" if capped else "升级设施     ›"
		upgrade.disabled = capped
		upgrade.add_theme_font_size_override("font_size",15)
	_line(panel,Rect2(22,309,266,1),BORDER)
	clock = _text(panel,23,321,"",15,AMBER)
	claim = _hit(panel,"Collect",Rect2(22,355,266,43),hub._collect,Color("dedfd9"))
	claim.add_theme_color_override("font_color",Color("171a1e"))
	claim.add_theme_color_override("font_hover_color",Color.BLACK)
	claim.add_theme_font_size_override("font_size",16)
	claim.text = "一键收取"
	_text(panel,23,407,"离线累计上限 12 小时",12,GRAY)
	_text(self,25,669,"舰内基建    /    %02d"%(meta.AREAS.keys().find(id)+1),14,WHITE,true)
	_text(self,26,689,"LANDSHIP   ·   FACILITIES",10,GRAY)

func _fabrication(panel: Control) -> void:
	panel.position = Vector2(1016,106)
	panel.size = Vector2(235,522)
	_line(panel,Rect2(0,0,235,347),Color("17191cdc"))
	_line(panel,Rect2(0,355,235,167),Color("17191cdc"))
	for y in [0,355]: _line(panel,Rect2(0,y,235,1),BORDER)
	_text(panel,14,11,"制造队列",16,WHITE,true)
	_text(panel,14,33,"PRODUCTION QUEUE",10,GRAY)
	_text(panel,182,15,"3 / 3",16)
	var i := 0
	for key in ["manufacture","factory","training"]:
		var item: String = meta.PRODUCTS[key]
		var y := 54+i*65
		var row := _hit(panel,"Line_"+key,Rect2(8,y,219,61),_confirm_line.bind(key),Color("ffffff0d"))
		_line(row,Rect2(0,0,2,61),AMBER if i==0 else BORDER)
		_icon(row,[0,1,2][i],10,15,30)
		_text(row,48,5,meta.ITEMS[item],14,WHITE,true)
		_text(row,48,26,"Lv.%d    +%d / 10 分钟"%[meta.room_level(key),meta.output(key)],12,GRAY)
		_text(row,170,6,"升级" if meta.room_level(key)<3 else "满级",12,AMBER)
		row.disabled = meta.room_level(key)>=3
		row.tooltip_text = "升级消耗："+hub._items(meta.room_cost(key)) if not row.disabled else "已达最高等级"
		_line(row,Rect2(48,49,153,2),BORDER)
		progress_bars.append(_line(row,Rect2(48,49,0,2),AMBER))
		i+=1
	clock = _text(panel,15,253,"",14,AMBER)
	claim = _hit(panel,"Collect",Rect2(12,287,211,42),hub._collect,Color("dedfd9"))
	claim.text = "一键收取"
	claim.add_theme_color_override("font_color",Color("171a1e"))
	claim.add_theme_color_override("font_hover_color",Color.BLACK)
	_text(panel,14,365,"资源储备",15,WHITE,true)
	_text(panel,14,386,"RESOURCES",10,GRAY)
	for key in ["lmd","ori_chip","parts","skill_book"]:
		var y := 409+["lmd","ori_chip","parts","skill_book"].find(key)*25
		_text(panel,15,y,meta.ITEMS[key],14,GRAY)
		var count := _text(panel,108,y,_number(meta.materials[key]),14)
		count.size.x=110
		count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_text(self,25,669,"制造站    /    02",14,WHITE,true)
	_text(self,26,689,"FABRICATION   BAY",10,GRAY)

func _confirm_line(id: String) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = meta.ITEMS[meta.PRODUCTS[id]]+"生产线"
	dialog.dialog_text = "升级至 Lv.%d，消耗 %s，额外用电 1。"%[meta.room_level(id)+1,hub._items(meta.room_cost(id))]
	dialog.ok_button_text = "确认升级"
	dialog.cancel_button_text = "取消"
	dialog.confirmed.connect(func(): hub._show.call_deferred("base",meta.improve(id)))
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()

func _fold_panel() -> void:
	hub.production_open = not hub.production_open
	_panel_state()

func _panel_state() -> void:
	info_panel.visible = hub.production_open
	if equipment: equipment.visible = not hub.production_open
	fold.text = "收起生产面板    ›" if info_panel.visible else "‹    生产管理"
	fold.position.x = 928 if info_panel.visible else 1104
	fold.size.x = 310 if info_panel.visible else 134
	if hub.area=="manufacture":
		fold.position = Vector2(1016,62)
		fold.size.x = 235

func _route(id: String) -> void:
	match id:
		"free": hub._deploy(-1)
		"menu","help","log": _open(id)
		"base": hub._room("ship")
		"armory": hub._room("armory")
		_: hub._show(id)

func _refresh() -> void:
	var now := int(Time.get_unix_time_from_system())
	if now==last_second or (not home and hub.area=="armory"): return
	last_second = now
	var batches: int = meta.batches(now)
	if home:
		ready_dot.visible = batches>0
		ready_dot.get_parent().tooltip_text = "%d 批物资可收取"%batches if batches else "舰内基建"
	else:
		var left: int = meta.PERIOD-maxi(0,now-meta.production_start)%meta.PERIOD
		clock.text = "%d 批物资可收取"%batches if batches else "下批物资     %02d:%02d"%[left/60,left%60]
		for bar in progress_bars:
			bar.size.x = 153. if batches>=meta.MAX_BATCHES else 153.*(1.-float(left)/meta.PERIOD)
		claim.disabled = batches==0
		claim.modulate.a = 1. if batches else .72

func _process(_delta: float) -> void:
	if home: _anchors()
	_refresh()

func _close() -> void:
	if is_instance_valid(overlay):
		remove_child(overlay)
		overlay.queue_free()
		overlay = null
	modal_id = ""

func _open(id: String) -> void:
	var toggle := id==modal_id
	_close()
	if toggle: return
	modal_id = id
	overlay = Control.new()
	overlay.size = size
	add_child(overlay)
	_hit(overlay,"Dismiss",Rect2(0,0,1280,720),_close,Color("08090b99"),Color.TRANSPARENT)
	var panel := Control.new()
	panel.position = Vector2(371,148)
	panel.size = Vector2(538,424)
	overlay.add_child(panel)
	_line(panel,Rect2(0,0,538,424),Color("171a1cf9"))
	_line(panel,Rect2(0,0,52,3),AMBER)
	_text(panel,28,24,{"menu":"菜单    /    MENU","log":"消息日志    /    LOG","help":"帮助    /    HELP"}[id],22,WHITE,true)
	_hit(panel,"Close",Rect2(450,16,69,44),_close,BAR).text = "返回"
	if id=="menu":
		var routes := ["map","crew","command","store","base","free"]
		var names := ["作战终端","干员档案","指挥官","物资仓库","舰内基建","自由作战"]
		for i in routes.size():
			_hit(panel,routes[i],Rect2(29+(i%2)*243,82+(i/2)*67,234,57),_route.bind(routes[i]),Color("ffffff10")).text=names[i]
		var full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		_hit(panel,"Display",Rect2(29,301,477,48),_fullscreen.bind(full),Color("ffffff1b")).text="切换到窗口" if full else "切换到全屏"
		_text(panel,30,376,"指挥官  Lv.%02d      ·      可用技能点  %d"%[meta.commander_level,meta.commander_skill_points],15,AMBER)
	elif id=="help":
		var rows := ["舰桥、装备库、宿舍、发电站支持右拖、滚轮和中键复位。","在地图上选择已开放关卡，编队后出击。","从底栏进入基建，选择舱室查看生产或升级。","电力不足时先升级发电站，收取会结算全舰物资。","出战后按 B、D 展开基地，L 派出后勤采矿。","按 Esc 收起弹窗，或从基建返回舰桥。"]
		for i in rows.size(): _text(panel,30,92+48*i,rows[i],16)
	else:
		_text(panel,30,81,"本次运行   /   最近 6 条",13,GRAY)
		if meta.ship_log.is_empty(): _text(panel,30,147,"暂无记录。完成战斗或收取基建产出后将在这里显示。",15)
		for i in meta.ship_log.size():
			_text(panel,30,123+44*i,meta.ship_log[i],15)

func _fullscreen(full: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	_close()

func _input(event: InputEvent) -> void:
	if is_instance_valid(hub.stage.bridge_scene) and not is_instance_valid(overlay) and event is InputEventMouse:
		hub.stage.bridge_scene.inspect(event)
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.keycode:
		KEY_F8: _route.call_deferred("map")
		KEY_F10: _open("menu")
		KEY_F11: _open("log")
		KEY_F12: _open("help")
		KEY_ESCAPE:
			if not is_instance_valid(overlay): return
			_close()
		_: return
	get_viewport().set_input_as_handled()
