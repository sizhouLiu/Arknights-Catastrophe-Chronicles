class_name RTSLevelCanvas
extends Control

signal changed
signal begin_edit
signal end_edit
signal picked(index: int)
signal hover_info(text: String)
signal feedback(text: String)

enum Tool { SELECT, WALL, MINE, ERASE, HIGH, LOW, RAMP, CLIFF }
const CYAN := Color("62e5d4")
const RED := Color("ff7869")
const HIGH_TINT := Color("cbe48b")
const GOLD := Color("ffbf55")
const OFF := Vector2i(-999,-999)
var layout: RTSLevel
var tool := Tool.SELECT
var marker := -1
var brush := 1
var amount := 120
var zoom := 1.0
var pan := Vector2.ZERO
var _hover := OFF
var _cursor_offset := Vector2.ZERO
var _last := OFF
var _painting := false
var _rectangle := false
var _panning := false
var _erasing := false
var _moving := false
var _grab := Vector2i.ZERO

func _ready() -> void:
	clip_contents = true
	mouse_default_cursor_shape = CURSOR_CROSS
	mouse_exited.connect(func():
		_hover = OFF
		hover_info.emit("")
		queue_redraw())

func fit() -> void:
	zoom = 1
	pan = Vector2.ZERO
	queue_redraw()

func pitch() -> float:
	return minf((size.x - 84) / layout.size.x, (size.y - 64) / layout.size.y) * zoom

func origin() -> Vector2:
	return ((size - Vector2(layout.size) * pitch()) * 0.5 + pan).round()

func cell_at(pos: Vector2) -> Vector2i:
	return Vector2i(((pos - origin()) / pitch()).floor())

func screen_cell(cell: Vector2i) -> Vector2:
	return origin() + (Vector2(cell) + Vector2(0.5,0.5)) * pitch()

func _inside(cell: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO,layout.size).has_point(cell)

func _clamp_pan() -> void:
	var limit := ((Vector2(layout.size) * pitch() - size) * 0.5 + Vector2(90,90)).max(Vector2.ZERO)
	pan = pan.clamp(-limit,limit)

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	var cell := cell_at(event.position)
	_hover = cell if _inside(cell) else OFF
	_cursor_offset = (event.position-screen_cell(cell))/pitch()
	queue_redraw()
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed and not _painting:
					var offset: Vector2 = (event.position - origin()) / pitch()
					zoom = clampf(zoom * (1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1/1.2),1,5)
					pan += event.position - origin() - offset * pitch()
					_clamp_pan()
			MOUSE_BUTTON_MIDDLE:
				_panning = event.pressed
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				if event.pressed and _inside(cell) and not _painting:
					_erasing = event.button_index == MOUSE_BUTTON_RIGHT
					_moving = not _erasing and tool == Tool.SELECT
					_grab = Vector2i.ZERO
					if _moving:
						var index := layout.marker_at(cell)
						if index >= 0:
							picked.emit(index)
							_grab = cell - layout.points[index]
						if marker < 0:
							feedback.emit("先在右侧选择位置，或直接拖动地图上的标记")
							return
					_rectangle = event.shift_pressed and not _edge_tool() and (_erasing or tool in [Tool.WALL, Tool.ERASE, Tool.HIGH, Tool.LOW])
					_painting = true
					begin_edit.emit()
					_last = cell
					if not _moving and not _rectangle:
						_paint(cell)
				elif not event.pressed and _painting:
					if _rectangle:
						_paint_rect(_rectangle_to(cell))
						_rectangle = false
					elif _moving:
						var anchor := cell - _grab
						if layout.can_move(marker,anchor):
							layout.points[marker] = anchor
							changed.emit()
						else:
							feedback.emit("请选无障碍的同一高度区域，避开标记和矿点")
					layout.prune_ramps()
					_painting = false
					_moving = false
					_grab = Vector2i.ZERO
					end_edit.emit()
	elif event is InputEventMouseMotion:
		if _panning:
			pan += event.relative
			_clamp_pan()
		elif _painting and not _moving and not _rectangle and _inside(cell):
			var steps := maxi(1, maxi(absi(cell.x - _last.x), absi(cell.y - _last.y)))
			if cell != _last:
				for i in range(1,steps+1):
					_paint(Vector2i(Vector2(_last).lerp(Vector2(cell),float(i)/steps).round()))
				_last = cell
	if _hover != OFF:
		var index := layout.marker_at(cell)
		var item := ""
		if _edge_tool():
			var neighbor := _neighbor(cell)
			if neighbor != OFF:
				item = "坡道" if layout.ramps.has(cell+neighbor) else "陡坡"
		elif index >= 0:
			item = RTSLevel.LABELS[index]
		elif layout.mines.has(cell):
			item = "晶矿  %d" % layout.mines[cell]
		elif layout.walls.has(cell):
			item = "障碍"
		var elevation := "高地" if layout.highlands.has(cell) else "低地"
		hover_info.emit("X %02d  Y %02d   %s  %s" % [cell.x,cell.y,elevation,item])

func _rectangle_to(cell: Vector2i) -> Rect2i:
	var corner := cell.clamp(Vector2i.ZERO,layout.size-Vector2i.ONE)
	return Rect2i(corner.min(_last), (corner-_last).abs()+Vector2i.ONE)

func _edge_tool() -> bool:
	return tool in [Tool.RAMP,Tool.CLIFF]

# Select the closest height-changing side, so either end can be clicked.
func _neighbor(cell: Vector2i) -> Vector2i:
	var best := OFF
	var score := -INF
	for side: Vector2i in RTSLevel.SIDES:
		var other := cell + side
		if not _inside(other) or layout.highlands.has(cell) == layout.highlands.has(other):
			continue
		var distance := _cursor_offset.dot(Vector2(side))
		if distance > score:
			best = other
			score = distance
	return best

func _paint_edge(cell: Vector2i) -> void:
	var other := _neighbor(cell)
	if other == OFF:
		feedback.emit("请点击高低地交界线")
		return
	var normal := other-cell
	var tangent := Vector2i(-normal.y,normal.x)
	var opening := tool == Tool.RAMP and not _erasing
	var count := 0
	for offset in range(-(brush >> 1),(brush >> 1)+1):
		var a := cell + tangent*offset
		var b := other + tangent*offset
		if not _inside(a) or not _inside(b) or layout.highlands.has(a) != layout.highlands.has(cell):
			continue
		if layout.set_ramp(a,b,opening):
			count += 1
	if count:
		feedback.emit("坡道已连通，可双向通行" if opening else "已封为陡坡，地面单位无法跨越")
		changed.emit()
	elif opening:
		feedback.emit("坡道两端需要空地，请移开障碍、晶矿或工厂")

func _paint(cell: Vector2i) -> void:
	if _edge_tool():
		_paint_edge(cell)
		return
	var mode := Tool.ERASE if _erasing else tool
	var radius := 0 if mode == Tool.MINE else brush >> 1
	_paint_rect(Rect2i(cell,Vector2i.ONE).grow(radius))

func _paint_rect(rect: Rect2i) -> void:
	var mode := Tool.ERASE if _erasing else tool
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var at := Vector2i(x,y)
			if not _inside(at):
				continue
			var index := layout.marker_at(at)
			if mode in [Tool.HIGH,Tool.LOW]:
				if index in [0,8,9]:
					# Keep the entire foundation at one elevation, even for a single brush tap.
					var base := layout.footprint(index,layout.points[index])
					for bx in range(base.position.x,base.end.x):
						for by in range(base.position.y,base.end.y):
							_set_height(Vector2i(bx,by),mode == Tool.HIGH)
				else:
					_set_height(at,mode == Tool.HIGH)
				continue
			if index >= 0:
				continue
			layout.walls.erase(at)
			layout.mines.erase(at)
			match mode:
				Tool.WALL: layout.walls[at] = true
				Tool.MINE: layout.mines[at] = amount
	changed.emit()

func _set_height(cell: Vector2i, raised: bool) -> void:
	if raised:
		layout.highlands[cell] = true
	else:
		layout.highlands.erase(cell)

func _draw_ramp(a: Vector2i, b: Vector2i, tint: Color) -> void:
	var center := (screen_cell(a) + screen_cell(b)) * 0.5
	var forward := Vector2(b-a) * pitch()
	var side := Vector2(-forward.y, forward.x)
	draw_line(center-forward*0.52,center+forward*0.52,Color("19232a"),pitch()*0.85)
	for i in [-1,0,1]:
		var at: Vector2 = center + forward * (i*0.31)
		draw_line(at-side*0.35,at+side*0.35,tint,maxf(1.5,pitch()*0.13))

func _text(at: Vector2, caption: String, tint: Color, font_size := 12) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	draw_string(font, (at + Vector2(-w*0.5,font_size*0.36)).round(),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,tint)

func _draw() -> void:
	if not layout:
		return
	var unit := pitch()
	var start := origin()
	var extent := Vector2(layout.size)*unit
	var bounds := Rect2(start, extent)
	draw_rect(Rect2(Vector2.ZERO,size),Color("0b141e"))
	draw_rect(bounds,Color("182a36"))
	for cell in layout.highlands:
		draw_rect(Rect2(start+Vector2(cell)*unit,Vector2.ONE*unit), Color("536747"))
	for axis in 2:
		var stride := Vector2.RIGHT if axis == 0 else Vector2.DOWN
		var across := Vector2.DOWN if axis == 0 else Vector2.RIGHT
		for i in range(layout.size[axis]+1):
			var at := start + stride * i * unit
			var major := i % 6 == 0
			draw_line(at,at + across * extent[1-axis], Color("395361") if major else Color("243b48"))
			if major:
				_text(at - across*16, "%02d" % i,Color("7792a4"),11)
	for cell in layout.walls:
		var rect := Rect2(start+Vector2(cell)*unit,Vector2.ONE*unit).grow(-0.6)
		draw_rect(rect,Color("647987"))
		draw_line(rect.position,rect.position+Vector2(rect.size.x,0),Color("a0b0b7"),1.5)
		draw_line(rect.position+Vector2(0,rect.size.y),rect.end,Color("394d5d"),2)
	for cell in layout.highlands:
		var center := screen_cell(cell)
		for side: Vector2i in RTSLevel.SIDES:
			if not layout.highlands.has(cell + side):
				var mid := center + Vector2(side)*unit*0.5
				var half := Vector2(side.y,side.x)*unit*0.5
				draw_line(mid-half,mid+half,HIGH_TINT,1.6)
	for edge in layout.ramps:
		var top := layout.ramps[edge]
		_draw_ramp(edge-top,top,GOLD)
	for cell in layout.mines:
		var center := screen_cell(cell)
		var points := PackedVector2Array()
		for v: Vector2 in [Vector2.UP,Vector2.LEFT,Vector2.DOWN,Vector2.RIGHT]:
			points.append(center + v * unit * 0.55)
		draw_circle(center,unit*0.87,Color("ffab3622"))
		draw_colored_polygon(points,GOLD)
		draw_colored_polygon(PackedVector2Array([points[0],points[2],points[3]]),Color("ed8334"))
		if unit >= 30:
			_text(center,str(layout.mines[cell]),Color("432912"),11)
	for i in layout.points.size():
		var box := layout.footprint(i,layout.points[i])
		var rect := Rect2(start+Vector2(box.position)*unit,Vector2(box.size)*unit)
		var tint := CYAN if i<8 else RED
		var center := rect.get_center()
		if i in [0,8,9]:
			draw_rect(rect.grow(-1),Color(tint,0.20))
			draw_rect(rect.grow(-1),tint,false,1.5)
			_text(center,["HQ","B","F"][[0,8,9].find(i)],tint,clampi(int(unit),10,18))
		else:
			draw_circle(center,unit*0.47,tint,true,-1,true)
			if unit >= 12:
				_text(center,RTSLevel.LABELS[i].trim_prefix("敌方").left(1),Color("0b1721"),clampi(int(unit*0.68),10,16))
		if i == marker and tool == Tool.SELECT:
			draw_rect(rect.grow(2),Color.WHITE,false,1.5)
	draw_rect(bounds,Color("577482"),false,1.0)
	if _inside(_hover):
		if _edge_tool():
			var other := _neighbor(_hover)
			if other != OFF:
				var dir := other - _hover
				var tangent := Vector2i(-dir.y,dir.x)
				for i in range(-(brush >> 1),(brush >> 1)+1):
					var a := _hover + tangent*i
					var b := other + tangent*i
					if _inside(a) and _inside(b) and layout.highlands.has(a) == layout.highlands.has(_hover) and layout.highlands.has(a) != layout.highlands.has(b):
						var valid := tool == Tool.RAMP and layout.ramp_allowed(a,b) and not (_painting and _erasing)
						_draw_ramp(a,b,CYAN if valid else RED)
			else:
				draw_rect(Rect2(start+Vector2(_hover)*unit,Vector2.ONE*unit),RED,false,1.6)
			return
		var overlay := HIGH_TINT if tool == Tool.HIGH else CYAN
		var span := Rect2i(_hover,Vector2i.ONE)
		if _rectangle:
			span = _rectangle_to(_hover)
		elif tool == Tool.SELECT and marker >= 0 and not (_painting and _erasing):
			span = layout.footprint(marker,_hover-_grab)
			if not layout.can_move(marker,_hover-_grab):
				overlay = RED
		elif tool in [Tool.WALL, Tool.ERASE, Tool.HIGH, Tool.LOW] or (_painting and _erasing):
			span = span.grow(brush >> 1)
		var preview := Rect2(start+Vector2(span.position)*unit,Vector2(span.size)*unit)
		draw_rect(preview,Color(overlay,0.22))
		draw_rect(preview,overlay,false,1.6)
