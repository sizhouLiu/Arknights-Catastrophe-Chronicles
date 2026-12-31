class_name RTSLevel
extends RefCounted

## Editor documents and fresh matches use independent copies of this layout.
const DEFAULT := "切尔诺伯格·第七区"
const CLASSIC := "前哨演练"
const BUILT_INS := [DEFAULT, "碎岩盆地", "灰脊矿区", CLASSIC]
const BUNDLED := "res://data/maps"
const KEYS := ["hq", "vanguard", "guard", "defender", "sniper", "caster", "medic", "specialist",
	"barracks", "factory", "worker", "raider_1", "raider_2"]
const LABELS := ["基地车", "先锋", "近卫", "重装", "狙击", "术士", "医疗", "特种",
	"敌方兵营", "敌方重工厂", "敌方先锋", "敌方守卫 1", "敌方守卫 2"]
const FACILITIES := [preload("res://data/buildings/barracks.tres"), preload("res://data/buildings/factory.tres")]
const SIDES := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var title := ""
var district := ""
var size := Vector2i(48,36)
var highlands: Dictionary[Vector2i, bool] = {}
# A cardinal edge has a unique doubled midpoint (a + b). Store its uphill end.
var ramps: Dictionary[Vector2i,Vector2i] = {}
var walls: Dictionary[Vector2i, bool] = {}
var mines: Dictionary[Vector2i, int] = {}
var points: Array[Vector2i] = []

static func blank(dimensions: Vector2i) -> RTSLevel:
	var layout := RTSLevel.new()
	layout.size = dimensions
	var mid := dimensions.y >> 1
	var right := dimensions.x - 5
	layout.points = [Vector2i(4,mid), Vector2i(9,mid-3), Vector2i(9,mid), Vector2i(9,mid+3),
		Vector2i(7,mid-3), Vector2i(7,mid), Vector2i(4,mid-3), Vector2i(7,mid+3),
		Vector2i(right,mid-3), Vector2i(right-1,mid+2), Vector2i(right-1,mid-5),
		Vector2i(right-3,mid-1), Vector2i(right-3,mid+2)]
	layout.mines[Vector2i(7,mid-6)] = 120
	layout.mines[Vector2i(right,mid-7)] = 120
	return layout

func copy() -> RTSLevel:
	var result := RTSLevel.new()
	result.size = size
	result.title = title
	result.district = district
	result.highlands.assign(highlands)
	result.ramps.assign(ramps)
	result.walls.assign(walls)
	result.mines.assign(mines)
	result.points.assign(points)
	return result

static func connected(raised: Dictionary, links: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	return raised.has(a) == raised.has(b) or links.has(a+b)

func ramp_allowed(a: Vector2i, b: Vector2i) -> bool:
	if (a-b).length_squared() != 1 or highlands.has(a) == highlands.has(b):
		return false
	var bounds := Rect2i(Vector2i.ZERO,size)
	for cell in [a,b]:
		if not bounds.has_point(cell) or walls.has(cell) or mines.has(cell) or marker_at(cell) in [8,9]:
			return false
	return true

func set_ramp(a: Vector2i, b: Vector2i, enabled: bool) -> bool:
	if not enabled:
		return ramps.erase(a+b)
	if not ramp_allowed(a,b):
		return false
	ramps[a+b] = a if highlands.has(a) else b
	return true

func prune_ramps() -> void:
	for edge: Vector2i in ramps.keys():
		var a := ramps[edge]
		if not ramp_allowed(a,edge-a):
			ramps.erase(edge)
		elif not highlands.has(a):
			ramps[edge] = edge-a

func footprint(index: int, anchor: Vector2i) -> Rect2i:
	if index == 0:
		# The HQ marker is its centre cell. Four cells require a symmetric
		# two-cell offset so deploy and map validation agree.
		return Rect2i(anchor - Vector2i(2,2), Vector2i(4,4))
	if index in [8,9]:
		return Rect2i(anchor, FACILITIES[index-8].footprint)
	return Rect2i(anchor, Vector2i.ONE)

func marker_at(cell: Vector2i) -> int:
	for i in points.size():
		if footprint(i, points[i]).has_point(cell):
			return i
	return -1

func can_move(index: int, anchor: Vector2i) -> bool:
	var area := footprint(index, anchor)
	if not Rect2i(Vector2i.ZERO, size).encloses(area):
		return false
	for i in points.size():
		if i != index and area.intersects(footprint(i, points[i])):
			return false
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var cell := Vector2i(x,y)
			if highlands.has(cell) != highlands.has(anchor) or walls.has(cell) or mines.has(cell):
				return false
	return true

## Flood-fill cardinal edges, equivalent to the game's no-corner-cutting A*.
func validation_error() -> String:
	var bounds := Rect2i(Vector2i.ZERO, size)
	var solid := walls.duplicate()
	for cell in mines:
		solid[cell] = true
	for i in points.size():
		if not can_move(i, points[i]):
			return LABELS[i] + " 占地冲突、跨越高低地或超出地图"
		if i in [8,9]:
			var rect := footprint(i, points[i])
			for y in range(rect.position.y, rect.end.y):
				for x in range(rect.position.x, rect.end.x):
					solid[Vector2i(x,y)] = true
	var open: Array[Vector2i] = [points[0]]
	var seen := {points[0]: true}
	while not open.is_empty():
		var pos: Vector2i = open.pop_back()
		for side: Vector2i in SIDES:
			var next := pos + side
			if bounds.has_point(next) and not solid.has(next) and not seen.has(next) and connected(highlands,ramps,pos,next):
				seen[next] = true
				open.append(next)
	for i in points.size():
		if i in [8,9]:
			if not _has_exit(footprint(i, points[i]), seen):
				return LABELS[i] + " 没有可达出口，请检查坡道和障碍"
		elif not seen.has(points[i]):
			return LABELS[i] + " 与基地之间没有通路，请检查坡道和障碍"
	for cell in mines:
		if not _has_exit(Rect2i(cell, Vector2i.ONE), seen):
			return "晶矿 %s 无法到达，请检查同高度采矿位和坡道" % cell
	return ""

func _has_exit(rect: Rect2i, seen: Dictionary) -> bool:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var cell := Vector2i(x,y)
			for side: Vector2i in SIDES:
				var exit_cell := cell + side
				if seen.has(exit_cell) and highlands.has(cell) == highlands.has(exit_cell):
					return true
	return false

func encode() -> Dictionary:
	var result := {"version":1, "size":[size.x,size.y], "walls":[], "mines":[], "highlands":[], "ramps":[], "starts":{}}
	if not district.is_empty():
		result.district = district
	for edge in ramps:
		var top := ramps[edge]
		var bottom := edge-top
		result.ramps.append([bottom.x,bottom.y,top.x,top.y])
	for cell in highlands:
		result.highlands.append([cell.x,cell.y])
	for cell in walls:
		result.walls.append([cell.x,cell.y])
	for cell in mines:
		result.mines.append([cell.x,cell.y,mines[cell]])
	for i in points.size():
		result.starts[KEYS[i]] = [points[i].x,points[i].y]
	return result

static func _ints(row: Variant, length: int) -> bool:
	if not row is Array or row.size() != length:
		return false
	for n in row:
		if not (n is int or n is float) or n < 0 or n > 9999 or floor(n) != n:
			return false
	return true

static func decode(raw: Variant) -> RTSLevel:
	if not raw is Dictionary or raw.get("version") != 1 or not _ints(raw.get("size"), 2):
		return null
	if not raw.get("starts") is Dictionary or not raw.get("walls") is Array or not raw.get("mines") is Array:
		return null
	var result := RTSLevel.new()
	result.size = Vector2i(raw.size[0], raw.size[1])
	if raw.get("district") == "sector07" and result.size == Vector2i(96,72):
		result.district = "sector07"
	if result.size.x < 24 or result.size.y < 18 or result.size.x > 96 or result.size.y > 72:
		return null
	var bounds := Rect2i(Vector2i.ZERO, result.size)
	# Version 1 maps without elevation data are flat.
	var raised: Variant = raw.get("highlands", [])
	if not raised is Array:
		return null
	for pair in raised:
		if not _ints(pair,2):
			return null
		var cell := Vector2i(pair[0],pair[1])
		if not bounds.has_point(cell) or result.highlands.has(cell):
			return null
		result.highlands[cell] = true
	for key in KEYS:
		var pos: Variant = raw.starts.get(key)
		if not _ints(pos,2):
			return null
		result.points.append(Vector2i(pos[0],pos[1]))
	for group in ["walls","mines"]:
		for row in raw[group]:
			if not _ints(row, 2 if group == "walls" else 3):
				return null
			var cell := Vector2i(row[0],row[1])
			if not bounds.has_point(cell) or result.walls.has(cell) or result.mines.has(cell):
				return null
			if group == "walls":
				result.walls[cell] = true
			elif row[2] > 0:
				result.mines[cell] = int(row[2])
			else:
				return null
	for i in result.points.size():
		if not result.can_move(i,result.points[i]):
			return null
	var links: Variant = raw.get("ramps",[])
	if not links is Array:
		return null
	for row in links:
		if not _ints(row,4):
			return null
		var a := Vector2i(row[0],row[1])
		var b := Vector2i(row[2],row[3])
		if result.ramps.has(a+b) or not result.set_ramp(a,b,true):
			return null
	return result

static func read(path: String) -> RTSLevel:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > 1048576:
		return null
	var result := decode(JSON.parse_string(file.get_as_text()))
	if result:
		result.title = path.get_file().get_basename()
	return result

func save(folder: String, filename: String) -> Error:
	if not filename.is_valid_filename() or filename.begins_with(".") or filename in BUILT_INS:
		return ERR_INVALID_PARAMETER
	var directory := ProjectSettings.globalize_path(folder)
	var err := DirAccess.make_dir_recursive_absolute(directory)
	if err != OK:
		return err
	var path := directory.path_join(filename + ".json")
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp,FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(encode(), "", false) + "\n")
	file.close()
	if not read(tmp):
		return ERR_FILE_CORRUPT
	err = DirAccess.rename_absolute(tmp,path)
	if err == OK:
		title = filename
	return err
