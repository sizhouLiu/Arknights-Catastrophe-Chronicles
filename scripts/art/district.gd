extends Node3D

## The grid owns collision. Partition matching solid cells into building lots.
const BLOCKS := preload("res://assets/city/industrial.glb")
const RUINS := preload("res://assets/city/ruins.glb")
const SHIP := preload("res://assets/city/landship.glb")
static var _meshes := {}

static func _finish(vehicle: bool, ore := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/art/weathered.gdshader")
	mat.set_shader_parameter("paint",preload("res://assets/city/paint.png"))
	mat.set_shader_parameter("orm",preload("res://assets/city/orm.png"))
	mat.set_shader_parameter("detail",preload("res://assets/city/normal.png"))
	mat.set_shader_parameter("grime",preload("res://assets/city/stains.jpg"))
	mat.set_shader_parameter("scan",preload("res://assets/city/alloy.jpg") if vehicle else preload("res://assets/city/cracks.jpg"))
	mat.set_shader_parameter("scan_nr",preload("res://assets/city/alloy_nr.jpg") if vehicle else preload("res://assets/city/cracks_nr.jpg"))
	mat.set_shader_parameter("vehicle",vehicle)
	mat.set_shader_parameter("ore",ore)
	return mat

static func _load_library() -> void:
	if _meshes.is_empty():
		for library in [BLOCKS,SHIP,RUINS]:
			var root: Node = library.instantiate()
			var mat := _finish(library==SHIP)
			var seam := _finish(false,true)
			seam.set_shader_parameter("deposit",library==BLOCKS)
			for child: MeshInstance3D in root.get_children():
				child.mesh.surface_set_material(0,seam if child.name in [&"Shard",&"Fracture",&"Rift"] else mat)
				_meshes[String(child.name)] = child.mesh
			root.free()

static func piece(id: String) -> MeshInstance3D:
	_load_library()
	var part := MeshInstance3D.new()
	part.name = id
	part.mesh = _meshes[id]
	return part

static func contact(parent: Node3D, width: float, depth: float, y: float) -> void:
	var shadow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(width,depth)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/art/contact.gdshader")
	plane.material = mat
	shadow.mesh = plane
	shadow.name = "Contact"
	shadow.position.y = y
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(shadow)

static func vessel(parent: Node3D, deployed: bool) -> void:
	var hull := piece("Landship")
	parent.add_child(hull)
	contact(hull,13.5,6.71,.047)
	parent.scale = Vector3.ONE * 0.537
	var sensor := piece("Sensor")
	parent.add_child(sensor)
	if not deployed:
		sensor.position.y = -0.74
		return
	var tween := parent.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(sensor,"position:y",0.0,0.9).from(-0.74)
	for side in [-1.0,1.0]:
		var deck := piece("Outrigger")
		parent.add_child(deck)
		if side < 0:
			deck.rotation.y = PI
		tween.tween_property(deck,"position:z",0.0,0.8).from(-side*2.54)

var _grid: RTSGridMap
var _lots := {}
var _batches := {}
var _smoke: QuadMesh

func _plume(at: Vector3, height: float) -> void:
	if not _smoke:
		_smoke = QuadMesh.new()
		var smoke := ShaderMaterial.new()
		smoke.shader = preload("res://scripts/art/ash.gdshader")
		smoke.set_shader_parameter("turbulence",preload("res://assets/city/stains.jpg"))
		_smoke.material = smoke
	var cloud := MeshInstance3D.new()
	cloud.mesh = _smoke
	cloud.position = at + Vector3(height*.13,height*.48,0)
	cloud.scale = Vector3(height*.75,height,1)
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.extra_cull_margin = height*.4
	cloud.visibility_range_end = 96
	add_child(cloud)


func _put(id: String, pos: Vector3, stretch := Vector3.ONE, angle := 0.0) -> void:
	if not _batches.has(id):
		_batches[id] = []
	_batches[id].append(Transform3D(Basis(Vector3.UP,angle).scaled(stretch),pos))

func build(grid: RTSGridMap, walls: Dictionary) -> void:
	_load_library()
	_grid = grid
	_lots = walls.duplicate()
	for cell in walls:
		grid.set_walkable(cell,false)
	# Largest rectangles first. Never cover a walkable cell or bridge a cliff.
	for size in [Vector2i(6,4),Vector2i(5,3),Vector2i(4,3),Vector2i(4,2),Vector2i(3,2),Vector2i(2,2),Vector2i(3,1),Vector2i(2,1),Vector2i.ONE]:
		for cell: Vector2i in _lots.keys():
			if not _lots.has(cell):
				continue
			if _fits(cell,size):
				_place(cell,size)
			elif size.x != size.y and _fits(cell,Vector2i(size.y,size.x)):
				_place(cell,Vector2i(size.y,size.x))
	for cell: Vector2i in walls:
		var h := hash(cell)
		if h%4!=0:
			continue
		var verge: Vector2i = cell+[Vector2i.UP,Vector2i.DOWN,Vector2i.RIGHT,Vector2i.LEFT][(h/4)%4]
		if grid.is_walkable(verge) and grid.high(cell)==grid.high(verge):
			_put("Grit",grid.cell_to_world(verge),Vector3.ONE*(.5+.07*(h%9)),h%13)
	# The outer ring hides the edge of the playable plate when panning.
	for layer in 2:
		for side in [-1,1]:
			for i in range(-11,12):
				var pos := Vector3(i*10+layer*4,0,side*(77+layer*9))
				_put("Citadel" if i%3 else "Heating",pos,Vector3(1.22,1.1+layer*1.1+absf(sin(i*3.4)),1.4))
			for i in range(-8,9):
				var pos := Vector3(side*(101+layer*9),0,i*10+layer*4)
				_put("Citadel" if i%4 else "Heating",pos,Vector3(1.17,1.0+layer*1.3+absf(sin(i*3.4)),1.6))
	for id: String in _batches:
		# Spatial batches limit offscreen rendering on the larger battlefield.
		var chunks := {}
		for xf: Transform3D in _batches[id]:
			var key := Vector2i(floori(xf.origin.x/40),floori(xf.origin.z/40))
			if not chunks.has(key):
				chunks[key] = []
			chunks[key].append(xf)
		for chunk: Array in chunks.values():
			var batch := MultiMeshInstance3D.new()
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _meshes[id]
			mm.instance_count = chunk.size()
			for i in chunk.size():
				mm.set_instance_transform(i,chunk[i])
			batch.multimesh = mm
			add_child(batch)
	_batches.clear()

func _fits(cell: Vector2i, size: Vector2i) -> bool:
	for y in size.y:
		for x in size.x:
			var at := cell+Vector2i(x,y)
			if not _lots.has(at) or _grid.high(at) != _grid.high(cell):
				return false
	return true

func _place(cell: Vector2i, size: Vector2i) -> void:
	for y in size.y:
		for x in size.x:
			_lots.erase(cell+Vector2i(x,y))
	var center := (_grid.cell_to_world(cell)+_grid.cell_to_world(cell+size-Vector2i.ONE))*0.5
	var angle := PI/2 if size.y > size.x else 0.0
	var wide := maxi(size.x,size.y)
	var depth := mini(size.x,size.y)
	var k := hash(cell)
	var id: String
	var scale_y := 1.0
	var width := 4.0
	var length := 3.0
	if depth >= 2 and wide >= 3:
		id = ["Depot","Apartments","Heating","Rift","Heating","Depot","Apartments"][k%7]
		if cell in [Vector2i(3,32),Vector2i(15,48),Vector2i(40,8),Vector2i(18,27)]:
			id = "Heating"
		elif cell in [Vector2i(1,30),Vector2i(22,31),Vector2i(9,26)]:
			id = "Apartments"
		elif cell in [Vector2i(13,32),Vector2i(32,38)]:
			id = "Rift"
		scale_y = 0.82+0.065*(k%6)
	elif depth == 2:
		id = "Gate"
		width = 2.0
		length = 2.0
		scale_y = 0.85
	elif wide > 1:
		id = "Main" if k%3 else "Bus"
		width = 3.0
		length = 1.0
	else:
		id = "Barrier"
		width = 1.0
		length = 1.0
	var scale_x := size.x/(length if angle else width)
	var scale_z := size.y/(width if angle else length)
	var stretch := Vector3(scale_x,scale_y,scale_z)
	_put(id,center,stretch,angle)
	if depth >= 2 and wide >= 3:
		var right := Vector3.RIGHT.rotated(Vector3.UP,angle)
		var front := Vector3.BACK.rotated(Vector3.UP,angle)
		var corner := center + front*(depth-.2)
		var verge := corner+front*.51
		var curb := Vector3(1,1,1)
		if angle:
			curb.z=wide*.25
		else:
			curb.x=wide*.25
		_put("Kerb",verge,curb,angle)
		corner += front*.52
		if id=="Heating":
			_plume(center-right*(wide*.71)-front*(depth*.33)+Vector3.UP*8.15*scale_y,10.0)
		if id=="Rift":
			_plume(corner+right*1.2+Vector3.UP*3.4*scale_y,10.7)
			var size_factor := 1.36 if cell==Vector2i(13,32) else .62+.13*(k%6)
			_put("Fracture",corner+right*.8+Vector3.UP*3.2*scale_y,Vector3(1,1.38,1.14)*size_factor,angle-.3*(k%11))
			_put("Collapse",corner+right*.98+front*.79,Vector3(1.18,1.58,1.09),angle)
			_put("Grit",corner+right*.62+front*1.49,Vector3.ONE*1.41,angle)
			_put("Pylon",corner+right*(wide-.61)+front*.27,Vector3.ONE,angle)
		var balcony := 4.08 if id=="Heating" else 3.36 if id=="Depot" else 6.82
		if id != "Rift" and k%3 != 0 and cell!=Vector2i(22,31):
			var root := center + front*(depth*.86) + right*(wide*.55) + Vector3.UP*balcony*scale_y
			_put("Fracture",root,Vector3.ONE*(.57+.086*(k%5)),angle+k%5)
		_put("Collapse",corner-right*(wide*.39),Vector3(1.17,.98,1.09),angle)
		if k%2 == 0 or id=="Rift":
			_put("Tree",corner+right*(wide-.82)+front*.37,Vector3.ONE*(.86+.18*(k%4)),k%29)
		if k%3 != 1 or id=="Rift":
			_put("ArcLight",corner-right*(wide-.1),Vector3.ONE,angle)
			_put("ArcLight",corner+right*(wide-.1),Vector3.ONE,angle+PI)
			var line := Vector3(1,1,1)
			if angle:
				line.z = wide*2-.2
			else:
				line.x = wide*2-.2
			_put("Cable",corner+Vector3.UP*3.54,line,angle)
	elif id=="Barrier" and k%8==0:
		_put("Tree",center,Vector3.ONE*.91,k%23)
