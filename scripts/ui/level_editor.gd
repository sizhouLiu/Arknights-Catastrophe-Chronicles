extends Control

signal play_requested(document: RTSLevel)
signal resume_requested

const CYAN := Color("68e3d4")
const AMBER := Color("ffbe59")
const RED := Color("ff8172")
const LIGHT := Color("e5eff4")
const DIM := Color("92acbd")
const SIZES := [Vector2i(24,18),Vector2i(32,24),Vector2i(48,36),Vector2i(64,48),Vector2i(80,60),Vector2i(96,72)]
const Tool := RTSLevelCanvas.Tool
var layout: RTSLevel
var folder := RTSLevel.BUNDLED if OS.has_feature("editor") else "user://maps"
var board := RTSLevelCanvas.new()
var filename := LineEdit.new()
var library := OptionButton.new()
var dimensions := OptionButton.new()
var _tools: Array[Button] = []
var _markers: Array[Button] = []
var _undo: Array[RTSLevel] = []
var _redo: Array[RTSLevel] = []
var _before: RTSLevel
var _undo_button: Button
var _redo_button: Button
var _status: Label
var _cursor: Label
var _stats: Label
var _confirm := ConfirmationDialog.new()
var _saved := ""
var _dirty: Label

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var base := ColorRect.new()
	base.color = Color("09121b")
	base.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(base)
	var root := VBoxContainer.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	_header(_row(_strip(root),10))
	var body := _row(root,8)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	_palette(_side(body,210))
	board.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(board)
	board.begin_edit.connect(_begin)
	board.end_edit.connect(_end)
	board.picked.connect(_pick)
	board.changed.connect(_refresh)
	board.feedback.connect(_say)
	_roster(_side(body,216))
	var bar := _row(_strip(root),14)
	_cursor = _label(bar,"",14,CYAN)
	_cursor.custom_minimum_size.x = 180
	board.hover_info.connect(func(text): _cursor.text = text)
	_status = _label(bar,"",14,LIGHT)
	_status.size_flags_horizontal = SIZE_EXPAND_FILL
	_status.clip_text = true
	_label(bar,"Shift 拖框    右键擦除    滚轮缩放    中键平移",14,DIM)
	add_child(_confirm)
	_confirm.confirmed.connect(_write)
	_refresh_library(layout.title)
	_install(layout)
	_saved = JSON.stringify(layout.encode())
	_refresh()
	_say("直接拖动标记调整出生位置，或选择笔刷绘制地形")

func _box(fill: Color, border := Color.TRANSPARENT, pad := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1 if border.a else 0)
	style.set_corner_radius_all(3)
	style.set_content_margin_all(pad)
	return style

func _strip(parent: Control) -> PanelContainer:
	var strip := PanelContainer.new()
	parent.add_child(strip)
	strip.add_theme_stylebox_override("panel",_box(Color("111e2a"),Color("243744"),12))
	return strip

func _side(parent: Control, width: int) -> VBoxContainer:
	var strip := _strip(parent)
	strip.custom_minimum_size.x = width
	var col := VBoxContainer.new()
	strip.add_child(col)
	col.add_theme_constant_override("separation",6)
	return col

func _row(parent: Control, gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	row.add_theme_constant_override("separation",gap)
	return row

func _label(parent: Control, text: String, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	parent.add_child(label)
	label.text = text
	label.add_theme_color_override("font_color",tint)
	label.add_theme_font_size_override("font_size",font_size)
	return label

func _button(parent: Control, caption: String, callback: Callable, tint := LIGHT, height := 36) -> Button:
	var button := Button.new()
	parent.add_child(button)
	button.text = caption
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size.y = height
	button.add_theme_font_size_override("font_size",14)
	button.add_theme_color_override("font_color",tint)
	button.add_theme_color_override("font_hover_color",Color.WHITE)
	button.add_theme_color_override("font_pressed_color",tint)
	button.add_theme_stylebox_override("normal",_box(Color("1a2a38"),Color("304757"),5))
	button.add_theme_stylebox_override("hover",_box(Color("263c4b"),tint,5))
	button.add_theme_stylebox_override("pressed",_box(Color(tint,0.17),tint,5))
	button.add_theme_stylebox_override("disabled",_box(Color("142331"),Color("22323e"),5))
	button.pressed.connect(callback)
	return button

func _header(row: HBoxContainer) -> void:
	_label(row,"关卡编辑器",22,LIGHT)
	_dirty = _label(row,"",13,AMBER)
	_dirty.custom_minimum_size.x = 48
	filename.placeholder_text = "输入关卡名"
	filename.max_length = 32
	filename.custom_minimum_size.x = 170
	filename.size_flags_horizontal = SIZE_EXPAND_FILL
	filename.clear_button_enabled = true
	row.add_child(filename)
	filename.text_changed.connect(func(_text): _mark_dirty())
	_button(row,"  保存  ",_save,CYAN)
	library.custom_minimum_size.x = 180
	library.fit_to_longest_item = false
	library.clip_text = true
	row.add_child(library)
	_button(row,"  打开  ",_open)
	_button(row,"  地图目录  ",_open_folder)
	_button(row,"  返回战局   F2  ",_resume)
	var play := _button(row,"   试玩   F6   ",_play,CYAN)
	play.add_theme_stylebox_override("normal",_box(CYAN,CYAN,6))
	play.add_theme_color_override("font_color",Color("10242a"))

func _palette(col: VBoxContainer) -> void:
	_label(col,"01    地图尺寸",16,CYAN)
	var row := _row(col,5)
	for size: Vector2i in SIZES:
		dimensions.add_item("%d × %d" % [size.x,size.y])
	dimensions.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(dimensions)
	_button(row," 新建 ",_new_level)
	col.add_child(HSeparator.new())
	_label(col,"02    地形笔刷",16,CYAN)
	var tools: Control = col
	for i in 8:
		if i in [4,6]:
			tools = _row(col,6)
		var labels := ["  1     移动标记","  2     绘制障碍","  3     放置晶矿","  4     擦除物件"," 5   高地"," 6   低地"," 7   坡道"," 8   陡坡"]
		var colors := [CYAN,LIGHT,AMBER,RED,RTSLevelCanvas.HIGH_TINT,CYAN,AMBER,RED]
		var button := _button(tools,labels[i],_choose.bind(i),colors[i],30)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		_tools.append(button)
	var brushes := _row(col,6)
	_label(brushes,"笔刷",14,DIM)
	var group := ButtonGroup.new()
	for n in [1,3,5]:
		var choice := _button(brushes,"%d×%d" % [n,n],_brush.bind(n),LIGHT,30)
		choice.toggle_mode = true
		choice.button_group = group
		choice.size_flags_horizontal = SIZE_EXPAND_FILL
		choice.button_pressed = n == 1
	var ores := _row(col,6)
	_label(ores,"单矿储量",14,DIM)
	var amount := SpinBox.new()
	amount.min_value = 1
	amount.max_value = 9999
	amount.value = 120
	amount.size_flags_horizontal = SIZE_EXPAND_FILL
	amount.value_changed.connect(func(n): board.amount = int(n))
	ores.add_child(amount)
	col.add_child(HSeparator.new())
	var edits := _row(col,6)
	_undo_button = _button(edits,"撤销",_restore.bind(true))
	_redo_button = _button(edits,"重做",_restore.bind(false))
	for button in [_undo_button,_redo_button]:
		button.size_flags_horizontal = SIZE_EXPAND_FILL
	var view := _row(col,6)
	_button(view,"全图   0",board.fit).size_flags_horizontal = SIZE_EXPAND_FILL
	_button(view,"检查通路",_validate,CYAN).size_flags_horizontal = SIZE_EXPAND_FILL
	_stats = _label(col,"",14,DIM)
	_stats.size_flags_vertical = SIZE_EXPAND_FILL
	_stats.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM

func _roster(col: VBoxContainer) -> void:
	for i in RTSLevel.LABELS.size():
		if i in [0,8]:
			_label(col,"03    我方部署" if i == 0 else "04    敌方部署",16,CYAN if i == 0 else RED)
		var button := _button(col,"",_pick.bind(i),CYAN if i < 8 else RED,31)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		_markers.append(button)
	var help := _label(col,"选中后点击地图重新定位\nHQ  基地车   B  兵营   F  重工厂",13,DIM)
	help.size_flags_vertical = SIZE_EXPAND_FILL
	help.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM

func _say(text: String, warning := false) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color",AMBER if warning else LIGHT)

func _brush(n: int) -> void:
	board.brush = n
	if board.tool in [Tool.SELECT,Tool.MINE]:
		_choose(Tool.WALL)

func _pick(index: int) -> void:
	_choose(Tool.SELECT)
	board.marker = index
	_markers[index].set_pressed_no_signal(true)
	_say(RTSLevel.LABELS[index] + "   点击空地放置，红框表示占地冲突")
	board.queue_redraw()

func _choose(index: int) -> void:
	board.tool = index
	board.marker = -1
	for i in _tools.size():
		_tools[i].set_pressed_no_signal(i == index)
	for marker in _markers:
		marker.set_pressed_no_signal(false)
	_say(["拖动地图标记，或先从右侧选择","左键拖动绘制障碍，按住 Shift 可填满矩形区域","单击或拖动放矿，再次点击可修改储量","左键拖动擦除障碍和矿点，按住 Shift 可框选擦除","新高地默认不可攀爬。用 7 在交界线开坡道","恢复低地。拖动涂抹，Shift 拖框，保留矿点与障碍","点击高低地交界线开坡道，右键封闭。笔刷可调宽度","点击交界线封闭坡道。无入口的高地可作地形屏障"][index])
	board.queue_redraw()

func _install(doc: RTSLevel) -> void:
	layout = doc
	board.layout = doc
	filename.text = doc.title if doc.title not in [RTSLevel.DEFAULT, RTSLevel.CLASSIC] else doc.title + " 副本"
	dimensions.select(SIZES.find(doc.size))
	board.fit()
	_choose(Tool.SELECT)
	_refresh()

func _refresh() -> void:
	for i in layout.points.size():
		var point := layout.points[i]
		_markers[i].text = "  %s     %02d, %02d" % [RTSLevel.LABELS[i],point.x,point.y]
	_stats.text = "%d × %d    坡道 %d\n晶矿 %d    总储量 %d" % [layout.size.x,layout.size.y,layout.ramps.size(),layout.mines.size(),layout.mines.values().reduce(func(a,b): return a+b,0)]
	_undo_button.disabled = _undo.is_empty()
	_redo_button.disabled = _redo.is_empty()
	board.queue_redraw()
	if not _before:
		_mark_dirty()

func _mark_dirty() -> void:
	_dirty.text = "已修改" if _saved != JSON.stringify(layout.encode()) else ""

func _begin() -> void:
	_before = layout.copy()
	if get_viewport().gui_get_focus_owner() is LineEdit:
		get_viewport().gui_release_focus()

func _end() -> void:
	if _before and _before.encode() != layout.encode():
		_undo.append(_before)
		if _undo.size() > 60:
			_undo.pop_front()
		_redo.clear()
	_before = null
	_refresh()

func _restore(back: bool) -> void:
	var source := _undo if back else _redo
	if source.is_empty() or _before:
		return
	var dest := _redo if back else _undo
	dest.append(layout)
	var doc: RTSLevel = source.pop_back()
	if doc.size == layout.size and doc.title == layout.title:
		layout = doc
		board.layout = doc
		_refresh()
	else:
		_install(doc)
	_say("已撤销" if back else "已重做")

func _new_level() -> void:
	_begin()
	var doc := RTSLevel.blank(SIZES[maxi(0, dimensions.selected)])
	doc.title = "新关卡"
	_install(doc)
	_end()
	_say("已创建空白地形，可撤销回上一张地图")

func _validate() -> bool:
	var problem := layout.validation_error()
	_say("检查通过，双方出生点、建筑出口和矿点均可到达" if problem.is_empty() else problem, not problem.is_empty())
	return problem.is_empty()

func _refresh_library(select := "") -> void:
	library.clear()
	var folders := [RTSLevel.BUNDLED]
	if folder != RTSLevel.BUNDLED:
		folders.append(folder)
	for dir in folders:
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for item in DirAccess.get_files_at(dir):
			if item.get_extension() == "json":
				library.add_item(item.get_basename())
				library.set_item_metadata(library.item_count-1,dir.path_join(item))
				if item.get_basename() == select:
					library.select(library.item_count-1)

func _open() -> void:
	if library.selected < 0:
		return
	var doc := RTSLevel.read(library.get_selected_metadata())
	if not doc:
		_say("地图格式有误，保留当前关卡",true)
		return
	_begin()
	_install(doc)
	_saved = JSON.stringify(doc.encode())
	_end()
	_say("已打开 " + doc.title + "，可撤销回上一张地图")

func _save() -> void:
	var title := filename.text.strip_edges()
	if not title.is_valid_filename() or title.begins_with(".") or title in [RTSLevel.DEFAULT,RTSLevel.CLASSIC]:
		_say("请填写有效的新关卡名，内置地图保留原版",true)
		return
	if FileAccess.file_exists(folder.path_join(title+".json")):
		_confirm.dialog_text = "覆盖已有地图「" + title + "」？"
		_confirm.popup_centered()
	else:
		_write()

func _write() -> void:
	var title := filename.text.strip_edges()
	var err := layout.save(folder,title)
	if err != OK:
		_say("无法保存地图   " + error_string(err),true)
		return
	_saved = JSON.stringify(layout.encode())
	_refresh_library(title)
	_refresh()
	var issue := layout.validation_error()
	_say("已保存 " + title + ".json" if issue.is_empty() else "已保存草稿，" + issue, not issue.is_empty())

func _open_folder() -> void:
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	OS.shell_open(path)

func _resume() -> void:
	get_viewport().gui_release_focus()
	resume_requested.emit()

func _play() -> void:
	if _validate():
		get_viewport().gui_release_focus()
		play_requested.emit(layout)

func _input(event: InputEvent) -> void:
	if _before or not visible or not event is InputEventKey or not event.pressed or event.echo or _confirm.visible:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if event.keycode == KEY_F2:
		_resume()
	elif event.keycode == KEY_F6:
		_play()
	elif event.is_command_or_control_pressed() and event.keycode == KEY_S:
		_save()
	elif focus is LineEdit:
		if event.keycode != KEY_ESCAPE:
			return
		focus.release_focus()
	elif event.keycode == KEY_ESCAPE:
		_resume()
	elif event.is_command_or_control_pressed() and event.keycode == KEY_Z:
		_restore(not event.shift_pressed)
	elif event.keycode >= KEY_1 and event.keycode <= KEY_8:
		_choose(event.keycode - KEY_1)
	elif event.keycode == KEY_0:
		board.fit()
	else:
		return
	get_viewport().set_input_as_handled()
