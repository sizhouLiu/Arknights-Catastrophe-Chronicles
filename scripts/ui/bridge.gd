extends Node3D

const Campaign := preload("res://scripts/meta/campaign.gd")
const Battle := preload("res://scripts/rts/early_prototype.gd")
const Models := preload("res://scripts/art/operator_model.gd")
const Home := preload("res://scripts/ui/bridge_home.gd")
const Stage := preload("res://scripts/art/ship_stage.gd")
const Relief := preload("res://scripts/ui/campaign_map.gd")
const INK := Color("0c1928")
const GLASS := Color("0a1625eb")
const ICE := Color("78ddff")
const PAPER := Color("eef3f5f5")
const GOLD := Color("ffbd61")
const MUTED := Color("a5bfd1")
const BLUE := Color("037fa5")
const WHITE := Color("f7fafb")
const VIEW := Vector2(1280,720)
var meta
var stage := Stage.new()
var ui := Control.new()
var page := ""
var area := "ship"
var production_open := false
var role := 0
var preview := 0
var selected := 0
var detail: Control
var chart: Control
var target := -1
var team: Array = []
var slot := 0
var filter := ""
const CARDS := preload("res://assets/ui/operator_cards.png")

func _ready() -> void:
	meta = get_node("/root/MetaProgression")
	role = meta.assistant_index
	preview = _equipped(role)
	selected = mini(meta.cleared,5)
	add_child(stage)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(ui)
	ui.size = VIEW
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_fit)
	_fit()
	_show(meta.return_page)
	meta.return_page = "home"

func _fit() -> void:
	var screen := get_viewport().get_visible_rect().size
	var factor := minf(screen.x/VIEW.x,screen.y/VIEW.y)
	ui.scale = Vector2.ONE*factor
	ui.position = (screen-VIEW*factor)*.5

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.keycode == KEY_ESCAPE and page != "home":
		_show("map" if page=="squad" and target>=0 else "home")

func _fill(parent: Node, rect: Rect2, color: Color, cut := 0.0) -> Polygon2D:
	var shape := Polygon2D.new()
	var w := rect.size.x
	var h := rect.size.y
	shape.position = rect.position
	shape.polygon = PackedVector2Array([Vector2(cut,0),Vector2(w,0),Vector2(w-cut,h),Vector2(0,h)])
	shape.color = color
	parent.add_child(shape)
	return shape

func _text(parent: Node, x: float,y: float, text: String, pt := 16, color := WHITE, width := 0, bold := false) -> Label:
	var label := Label.new()
	label.position = Vector2(x,y)
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",pt)
	label.add_theme_color_override("font_color",color)
	if bold:
		var face := FontVariation.new()
		face.base_font = ThemeDB.fallback_font
		face.variation_embolden = .75
		label.add_theme_font_override("font",face)
	if width:
		label.size.x = width
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func _button(parent: Node, rect: Rect2, title: String, callback: Callable, bg := PAPER, fg := INK, pt := 18, sub := "") -> Button:
	var button := Button.new()
	if not title.is_empty():
		button.name = title.replace("/","_").replace(".","_")
	button.position = rect.position
	button.size = rect.size
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	parent.add_child(button)
	var slope := minf(rect.size.y*.135,19)
	var panel := _fill(button,Rect2(Vector2.ZERO,rect.size),bg,slope)
	var x := 15+slope*.58
	var y := (rect.size.y-pt*1.37-(22 if sub else 0))*.5
	_text(button,x,y,title,pt,fg,0,true)
	if sub:
		_text(button,x,y+pt*1.36+4,sub,13,fg.lerp(bg,.22))
	if callback.is_valid():
		button.mouse_entered.connect(func(): panel.color = bg.lerp(ICE,.34))
		button.mouse_exited.connect(func(): panel.color = bg)
		button.pressed.connect(callback,CONNECT_DEFERRED)
	else:
		button.disabled = true
		button.modulate.a = .61
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	return button

func _clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

func _show(id: String, message := "") -> void:
	page = id
	_clear(ui)
	stage.visible = page not in ["map","squad"]
	if page == "squad":
		_fill(ui,Rect2(0,0,1280,720),Color("0a1726"))
	elif page == "map":
		chart = Relief.new()
		chart.size = VIEW
		ui.add_child(chart)
		chart.setup(Campaign.TITLES,meta.cleared,selected)
		chart.picked.connect(_mission)
	else:
		var shown: int = role if page=="crew" else meta.assistant_index
		stage.show_area(area if page=="base" else ("crew" if page=="crew" else "home"),shown,preview if page=="crew" else _equipped(shown))
	if page in ["command","store"]:
		_fill(ui,Rect2(0,0,1280,720),Color("071420c5"))
	if id not in ["home","base"]:
		_header()
	match id:
		"home", "base": _deck()
		"map":
			detail = Control.new()
			detail.position = Vector2(895,110)
			detail.size = Vector2(346,510)
			ui.add_child(detail)
			_mission(selected)
			_button(ui,Rect2(38,644,174,47),"路线复位",_reset_map,GLASS,ICE)
			_text(ui,234,657,"拖动平移    /    滚轮缩放    /    点击节点查看行动情报",15)
		"crew": _crew()
		"command": _command()
		"store": _store()
		"squad": _squad()
	if not meta.save_error.is_empty(): message = meta.save_error
	if not message.is_empty():
		var toast := _text(ui,0,77,"   "+message+"   ",16,Color("ffe459") if page in ["base","home"] else GOLD)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("141619ed") if page in ["base","home"] else INK
		toast.add_theme_stylebox_override("normal",style)
		toast.position.x = (1280-toast.get_combined_minimum_size().x)*.5
		if meta.save_error.is_empty(): toast.create_tween().tween_property(toast,"modulate:a",0.,.4).set_delay(2.5)

func _header() -> void:
	_fill(ui,Rect2(0,0,1280,68),Color("09131fdf"))
	_fill(ui,Rect2(0,66,144,3),ICE)
	_button(ui,Rect2(18,11,126,44),"‹   舰桥",_show.bind("home"),Color("24435c"),WHITE)
	_text(ui,165,18,{"map":"作战终端","crew":"干员档案","command":"指挥专精","store":"物资仓库","squad":"编队"}[page],22,WHITE,0,true)
	var x := 526
	for item in meta.ITEMS:
		_fill(ui,Rect2(x,18,2,32),Color("456174"))
		_text(ui,x+12,11,meta.ITEMS[item],12,MUTED)
		_text(ui,x+12,28,str(meta.materials[item]),19,WHITE,0,true)
		x += 113
	_button(ui,Rect2(1100,11,150,44),"技能点   %02d"%meta.commander_skill_points,_show.bind("command"),Color("213748"),GOLD,16)

func _deck() -> void:
	var console := Home.new()
	ui.add_child(console)
	console.setup(self)

func _reset_map() -> void:
	chart.reset_view()

func _mission(index: int) -> void:
	selected = index
	_clear(detail)
	var open: bool = meta.unlocked(index)
	var first: bool = index >= meta.cleared
	var loot := Campaign.reward(index,first)
	_fill(detail,Rect2(0,0,346,510),GLASS)
	_fill(detail,Rect2(0,0,346,4),GOLD if open else MUTED)
	_text(detail,25,20,"灰烬之下     /     CC-%02d"%(index+1),16,ICE)
	_text(detail,24,54,Campaign.TITLES[index],31,WHITE,0,true)
	_text(detail,25,116,Campaign.ORDERS[index],17,GOLD,294,true)
	_text(detail,25,172,Campaign.BRIEFS[index],16,MUTED,292)
	_fill(detail,Rect2(25,269,296,1),Color("43627a"))
	_text(detail,25,286,("首次通关" if first else "重复作战")+"      /      EXP   +%d"%loot.xp,17,WHITE)
	_text(detail,25,324,"龙门币 × %d    精密零件 × %d\n源石芯片 × %d    作战记录 × %d\n技巧概要 × %d"%[loot.lmd,loot.parts,loot.ori_chip,loot.combat_record,loot.skill_book],15,ICE)
	var title := "开始行动   ›" if open else "请先完成 CC-%02d"%index
	_button(detail,Rect2(22,419,302,65),title,_deploy.bind(index) if open else Callable(),GOLD if open else PAPER,INK,22)

func _items(values: Dictionary) -> String:
	var parts := PackedStringArray()
	for key in meta.ITEMS:
		if values.has(key): parts.append("%s × %d"%[meta.ITEMS[key],values[key]])
	return "     ".join(parts)

func _deploy(id: int) -> void:
	if id>=0 and not meta.unlocked(id): return
	target = id
	team = meta.squad.duplicate()
	slot = team.size()
	_show("squad")

func _launch() -> void:
	if team.is_empty(): return
	meta.squad = team.duplicate()
	meta.save_progress()
	var game = load("res://scenes/main.tscn").instantiate()
	game.mission = target
	game.squad = team.duplicate()
	get_tree().change_scene_to_node(game)

func _card(parent: Node, rect: Rect2, id: int) -> void:
	# Crop the 160 x 200 bust to the target aspect ourselves, keeping the head in frame.
	var aspect := rect.size.x / rect.size.y
	var region := Rect2((id-1)*160, 0, 160, 200)
	if aspect >= .8:
		region.size.y = 160.0 / aspect
		region.position.y = (200.0 - region.size.y) * .3
	else:
		region.size.x = 200.0 * aspect
		region.position.x += (160.0 - region.size.x) * .5
	var cut := AtlasTexture.new()
	cut.atlas = CARDS
	cut.region = region
	# Expand mode must be set before size, or the texture's own size wins as the minimum.
	var frame := Control.new()
	frame.position = rect.position
	frame.size = rect.size
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(frame)
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.texture = cut
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _squad() -> void:
	var where := "自由作战   /   %s" % Campaign.TITLES[4] if target < 0 else "CC-%02d   /   %s" % [target+1,Campaign.TITLES[target]]
	_text(ui,40,88,where,16,ICE)
	_text(ui,40,110,"出战编队   %d / 5" % team.size(),26,WHITE,0,true)
	for i in 5:
		var x := 40+i*164
		var picked: bool = i < team.size()
		var marked: bool = i == slot and slot < team.size()
		var frame := _button(ui,Rect2(x,148,154,214),"",_pick_slot.bind(i),PAPER if marked else Color("13263b"),INK)
		if picked:
			var id: int = team[i]
			_card(frame,Rect2(6,6,142,156),id)
			_fill(frame,Rect2(0,162,154,52),Color("0c1928f2"))
			_text(frame,12,167,Models.NAMES[id],18,WHITE,0,true)
			_text(frame,12,190,Models.role_of(id)+"   Lv.%02d"%meta.get_operator_level(Models.role_of(id)),13,ICE)
			_button(frame,Rect2(118,8,30,28),"×",_drop.bind(i),Color("8a2f2a"),WHITE,15)
		else:
			_text(frame,62,76,"+",44,MUTED)
			_text(frame,40,140,"空位  %d"%(i+1),15,MUTED)
	var x := 40
	for title in [""]+Models.GROUPS.keys():
		var label: String = "全部" if title=="" else title
		_button(ui,Rect2(x,376,72,36),label,_set_filter.bind(title),PAPER if title==filter else GLASS,INK if title==filter else WHITE,15)
		x += 78
	var shown: Array = []
	for title in Models.GROUPS:
		if filter=="" or title==filter:
			shown.append_array(Models.GROUPS[title])
	for i in shown.size():
		var id: int = shown[i]
		var col := i%10
		var row := i/10
		var inside: bool = id in team
		var tile := _button(ui,Rect2(40+col*82,422+row*146,76,138),"",_toggle.bind(id),ICE if inside else GLASS,INK)
		_card(tile,Rect2(4,4,68,96),id)
		_text(tile,7,104,Models.NAMES[id],14,INK if inside else WHITE,0,true)
		_text(tile,7,121,Models.role_of(id),11,INK if inside else MUTED)
		if inside:
			_fill(tile,Rect2(52,4,20,20),GOLD)
			_text(tile,57,3,str(team.find(id)+1),13,INK,0,true)
	_fill(ui,Rect2(880,148,360,340),GLASS,14)
	_text(ui,906,170,"作战说明",18,GOLD,0,true)
	_text(ui,906,204,"开局只部署编入的干员，未编入的职业不会出现在战场上。基地车和兵营照常可用。",15,MUTED,300)
	_text(ui,906,282,"同职业可同时编入多名干员，共享该职业的等级与技能。",15,MUTED,300)
	var gather := team.any(func(id): return Models.role_of(id) in ["先锋","后勤"])
	_text(ui,906,346,"已编入可采矿干员" if gather else "未编入先锋或后勤",15,ICE if gather else Color("ff9a6e"),300,true)
	_text(ui,906,372,"战斗中展开基地后，按 L 消耗 15 原石派出后勤，后勤会自动采集最近的晶矿。",14,MUTED,300)
	_button(ui,Rect2(880,500,170,52),"清空编队",_clear_team,Color("28465c"),WHITE,17)
	_button(ui,Rect2(1060,500,180,52),"恢复上次",_restore_team,Color("28465c"),WHITE,17)
	_button(ui,Rect2(880,566,360,96),"出击   ›" if not team.is_empty() else "至少编入 1 名干员",_launch if not team.is_empty() else Callable(),GOLD if not team.is_empty() else PAPER,INK,26)

func _pick_slot(i: int) -> void:
	# A filled slot becomes the replacement target; an empty one just means "append".
	slot = i if i < team.size() else team.size()
	_show("squad")

func _drop(i: int) -> void:
	team.remove_at(i)
	slot = team.size()
	_show("squad")

func _toggle(id: int) -> void:
	if id in team:
		_drop(team.find(id))
		return
	if slot < team.size():
		team[slot] = id
	elif team.size() < 5:
		team.append(id)
	else:
		_show("squad","编队已满，请先移出一名干员")
		return
	slot = team.size()
	_show("squad")

func _set_filter(title: String) -> void:
	filter = title
	_show("squad")

func _clear_team() -> void:
	team.clear()
	slot = 0
	_show("squad")

func _restore_team() -> void:
	team = meta.squad.duplicate()
	slot = team.size()
	_show("squad")

func _equipped(index: int) -> int:
	return Models.chosen(Battle.ROSTER[index].title,meta.appearances)

func _crew() -> void:
	for i in Battle.ROSTER.size():
		var op: OperatorTemplate = Battle.ROSTER[i]
		_button(ui,Rect2(22,126+i*70,160,61),op.title+"   Lv.%02d"%meta.get_operator_level(op.title),_choose.bind(i),PAPER if i==role else GLASS,INK if i==role else WHITE,16)
	var p: OperatorTemplate = Battle.ROSTER[role].duplicate()
	meta.apply_training(p)
	var lv: int = meta.get_operator_level(p.title)
	var skill: int = meta.skill_level(p.title)
	_fill(ui,Rect2(690,115,545,531),GLASS,27)
	_text(ui,756,140,"OP-%02d     /     %s     ·     同职业共享养成"%[preview,p.title],15,ICE)
	_text(ui,754,172,"%s    Lv.%02d"%[Models.NAMES[preview],lv],33,WHITE,0,true)
	_text(ui,754,233,"%s    /    生命 %d     效能 %d"%[p.specialty,p.max_hp,p.power],18)
	_text(ui,754,279,"%s    Lv.%d     ·    每秒回复 %.2f SP"%[OperatorTemplate.SKILL_NAMES[p.skill],skill,p.sp_per_second],17,ICE)
	_text(ui,754,310,OperatorTemplate.SKILL_INFO[p.skill],15,MUTED)
	_text(ui,754,360,"下一级    /    生命 +6   效能 +3" if lv<30 else "已满级",16,GOLD)
	_text(ui,754,390,_items(meta.level_cost(p.title)) if lv<30 else "",14,WHITE,425)
	_button(ui,Rect2(747,443,199,68),"突破" if lv%5==0 and lv<30 else "提升等级",_train.bind(false) if lv<30 else Callable(),PAPER,INK,19)
	_button(ui,Rect2(954,443,219,68),"技能强化",_train.bind(true) if skill<10 else Callable(),BLUE,WHITE,18,"技巧概要 × 1   /   回复 +10%")
	var equipped := preview == _equipped(role)
	_button(ui,Rect2(745,546,198,55),"已出战" if equipped else "设为出战",Callable() if equipped else _equip,BLUE,WHITE)
	var on_duty: bool = role == meta.assistant_index and equipped
	_button(ui,Rect2(951,546,220,55),"默认档案" if on_duty else "出战并设为默认",Callable() if on_duty else _assign,Color("28465c"),WHITE)
	var options: Array = Models.GROUPS[p.title]
	for i in options.size():
		var id: int = options[i]
		var left := 423.0-options.size()*53.0+i*106
		_button(ui,Rect2(left,631,101,51),Models.NAMES[id],_preview.bind(id),PAPER if id==preview else GLASS,INK if id==preview else WHITE,17)

func _preview(id: int) -> void:
	preview = id
	_show("crew")

func _equip() -> void:
	meta.appearances[Battle.ROSTER[role].title] = preview
	meta.save_progress()
	_show("crew","已设置出战干员 · "+Models.NAMES[preview])

func _assign() -> void:
	meta.assistant_index = role
	meta.appearances[Battle.ROSTER[role].title] = preview
	meta.save_progress()
	_show("crew","已设为默认干员档案")

func _choose(i: int) -> void:
	role = i
	preview = _equipped(role)
	_show("crew")

func _train(skill: bool) -> void:
	var title: String = Battle.ROSTER[role].title
	var ok: bool = meta.upgrade_operator_skill(title) if skill else meta.upgrade_operator(title)
	_show("crew","强化成功，下次作战生效" if ok else "材料不足或已满级")

func _command() -> void:
	_text(ui,65,112,"指挥官   LV.%02d"%meta.commander_level,33,WHITE,0,true)
	_text(ui,374,127,"等级已满" if meta.commander_level>=30 else "EXP   %d / %d     ·     每次升级获得 1 点，点击下方项目学习"%[meta.commander_xp,meta._xp_for_next_level()],17,MUTED)
	var i := 0
	for key in meta.SKILLS:
		var entry: Array = meta.SKILLS[key]
		var lv: int = meta.rank_of(key)
		var col := i%3
		var row := i/3
		var cap: int = meta.skill_cap(key)
		var card := _button(ui,Rect2(57+col*393,181+row*114,380,102),entry[0]+"     %d / %d"%[lv,cap],_learn.bind(key) if lv<cap else Callable(),BLUE if lv else GLASS,WHITE,21,entry[1])
		_fill(card,Rect2(17,0,110,3),ICE if entry[2] else GOLD)
		_text(card,251,10,"主动  %ds"%entry[2] if entry[2] else "被动",14,ICE if entry[2] else GOLD)
		i+=1
	_text(ui,71,651,"每次学习消耗 1 点    /    主动指令在战斗左侧释放    /    被动能力自动生效",16,WHITE)

func _learn(key: String) -> void:
	_show("command","已学习 · "+meta.SKILLS[key][0] if meta.learn(key) else "技能点不足，请完成战役升级")

func _room(id: String) -> void:
	if not Home.ROOMS.has(id) or id == "home": return
	area = id
	production_open = id not in ["dorm","power","armory"]
	_show("base")

func _upgrade() -> void:
	_show("base",meta.improve(area))

func _collect() -> void:
	var gain: Dictionary = meta.collect()
	_show("base","尚无产出" if gain.is_empty() else "已收取    "+_items(gain))

func _store() -> void:
	_text(ui,91,128,"物资清单    /    INVENTORY",31,WHITE,0,true)
	var i := 0
	for key in meta.ITEMS:
		var y := 209+i*76
		_fill(ui,Rect2(90,y,1084,66),GLASS,9)
		_text(ui,121,y+17,meta.ITEMS[key],20,WHITE,0,true)
		_text(ui,370,y+18,"× %d"%meta.materials[key],19,ICE)
		_text(ui,573,y+19,["贸易中心   /   干员培养与设施升级","宿舍   /   干员升级","制造站   /   干员升级","全舰生产   /   主动技能强化","全舰生产   /   设施升级和干员突破"][i],17,MUTED)
		i+=1
	_button(ui,Rect2(90,616,238,57),"前往基建",_show.bind("base"),BLUE,WHITE)
	_button(ui,Rect2(340,616,238,57),"前往干员档案",_show.bind("crew"))
