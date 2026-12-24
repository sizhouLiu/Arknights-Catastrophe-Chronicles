class_name RTSTerrain
extends RefCounted

## Shared surface for terrain rendering, fog, cursor picking and ground movement.
## Steep banks span two subdivisions. Only marked ramps run from center to center.
const RISE := 1.25
const DIVISIONS := 6
const HALF := DIVISIONS >> 1
var highlands: Dictionary[Vector2i,bool] = {}
var ramps: Dictionary[Vector2i,Vector2i] = {}
var _ramp_mask := PackedByteArray()
var _origin: Vector3
var _stride: int
var _steps: Vector2i
var _step: float
var _vertices := PackedVector3Array()
var _mesh: ArrayMesh

func _init(size: Vector2i, cell_size: float, origin: Vector3, raised: Dictionary, links: Dictionary = {}) -> void:
	highlands.assign(raised)
	ramps.assign(links)
	_origin = origin
	_steps = size * DIVISIONS
	_step = cell_size / DIVISIONS
	_stride = _steps.x + 1
	_vertices.resize(_stride * (_steps.y + 1))
	for z in _steps.y + 1:
		for x in _stride:
			var cell := Vector2i(x,z) / DIVISIONS
			var cells := Rect2i(cell, Vector2i.ONE)
			if x % DIVISIONS == 0:
				cells = cells.grow_side(SIDE_LEFT,1)
			if z % DIVISIONS == 0:
				cells = cells.grow_side(SIDE_TOP,1)
			cells = cells.intersection(Rect2i(Vector2i.ZERO, size))
			var count := 0
			for j in range(cells.position.y,cells.end.y):
				for i in range(cells.position.x,cells.end.x):
					count += int(highlands.has(Vector2i(i,j)))
			var height := RISE * count / cells.get_area()
			_vertices[z*_stride+x] = origin + Vector3(x*_step,height,z*_step)

	_ramp_mask.resize(_vertices.size())
	for edge in ramps:
		_grade_ramp(edge,ramps[edge])

func _grade_ramp(edge: Vector2i, top: Vector2i) -> void:
	var uphill := top * 2 - edge
	var tangent := Vector2i(-uphill.y,uphill.x)
	var center := (edge + Vector2i.ONE) * HALF
	for along in range(-HALF+1,HALF):
		for across in range(-HALF,HALF+1):
			if absi(across) == HALF:
				# Adjacent parallel entrances share a flush seam.
				var side := tangent * signi(across)
				if ramps.get(edge + side*2,Vector2i(-1,-1)) != top + side:
					continue
			var vertex := center + uphill*along + tangent*across
			var index := vertex.y*_stride+vertex.x
			var pos := _vertices[index]
			pos.y = _origin.y + RISE * (0.5 + float(along)/DIVISIONS)
			_vertices[index] = pos
			_ramp_mask[index] = 1

func surface() -> ArrayMesh:
	if _mesh:
		return _mesh
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in _steps.y + 1:
		for x in _stride:
			var index := z*_stride+x
			builder.set_color(Color(float(_ramp_mask[index]),0,0))
			builder.set_uv(Vector2(x,z)/Vector2(_steps))
			builder.add_vertex(_vertices[index])
			if z < _steps.y and x < _steps.x:
				# Clockwise winding from above. The shared diagonal runs NE to SW.
				builder.add_index(index)
				builder.add_index(index+1)
				builder.add_index(index+_stride)
				builder.add_index(index+1)
				builder.add_index(index+_stride+1)
				builder.add_index(index+_stride)
	builder.generate_normals()
	_mesh = builder.commit()
	return _mesh

func height_at(point: Vector3) -> float:
	var sample := Vector2(point.x-_origin.x,point.z-_origin.z) / _step
	var cell := Vector2i(sample.floor()).clamp(Vector2i.ZERO,_steps-Vector2i.ONE)
	var uv := (sample - Vector2(cell)).clamp(Vector2.ZERO,Vector2.ONE)
	var i := cell.y * _stride + cell.x
	var b := _vertices[i+1].y
	var c := _vertices[i+_stride].y
	if uv.x + uv.y <= 1:
		return _vertices[i].y * (1-uv.x-uv.y) + b*uv.x + c*uv.y
	return _vertices[i+_stride+1].y * (uv.x+uv.y-1) + b*(1-uv.y) + c*(1-uv.x)

func pick(origin: Vector3, direction: Vector3, floor_hit: Vector3) -> Vector3:
	# Only test triangles along the short ray segment between the two height planes.
	var top := floor_hit + direction * (RISE / direction.y)
	var a := (top - _origin) / _step
	var b := (floor_hit - _origin) / _step
	var nearest := floor_hit
	for z in range(maxi(0, floori(minf(a.z,b.z))), mini(_steps.y, floori(maxf(a.z,b.z))+1)):
		for x in range(maxi(0, floori(minf(a.x,b.x))), mini(_steps.x, floori(maxf(a.x,b.x))+1)):
			var i := z*_stride+x
			var ne := _vertices[i+1]
			var sw := _vertices[i+_stride]
			for corner in [_vertices[i],_vertices[i+_stride+1]]:
				var hit: Variant = Geometry3D.ray_intersects_triangle(origin,direction,corner,ne,sw)
				if hit != null and hit.y > nearest.y:
					nearest = hit
	return nearest
