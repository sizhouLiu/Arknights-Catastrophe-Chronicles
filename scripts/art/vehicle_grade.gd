extends RefCounted

## A visual suspension plane. Navigation and targeting keep their upright physics root.
## Both height and tilt come from the same continuous ramp profile, including when
## stopped. Never sample across the sheer banks beside a narrow ramp.
var _last_position := Vector3.INF
var _last_heading := Basis.IDENTITY
var _last_pose := Transform3D.IDENTITY
var _weight := 0.0
var _grade := Vector3.ZERO
var _distance := 0.0
var _half_run := 0.0

func pose(grid: RTSGridMap, center: Vector3, heading: Basis, half_span: float, half_width: float) -> Transform3D:
	if not grid.terrain or grid.terrain.ramps.is_empty():
		_grade = Vector3.ZERO
		_last_position = Vector3.INF
		return Transform3D.IDENTITY
	if center == _last_position and heading == _last_heading: return _last_pose
	_last_position = center
	_last_heading = heading
	_last_pose = Transform3D.IDENTITY
	_grade = Vector3.ZERO
	_half_run = grid.cell_size*.5
	var best := INF
	for edge: Vector2i in grid.terrain.ramps:
		var top: Vector2i = grid.terrain.ramps[edge]
		var step := top*2-edge
		var uphill := Vector3(step.x,0,step.y)
		var relative := center - grid.cell_to_world(top) + uphill*_half_run
		var along := relative.dot(uphill)
		if absf(along) >= _half_run+half_span+half_width: continue
		var across := absf(relative.dot(uphill.cross(Vector3.UP)))
		if across > _half_run or across+absf(along) >= best: continue
		# Keep parallel lanes flush at their common seam. Fade the outer edge
		# across the same two terrain subdivisions used by the ramp mesh.
		_weight = 1.0
		if across > _half_run*.67:
			var side := Vector2i(-step.y,step.x)
			if relative.dot(uphill.cross(Vector3.UP)) < 0: side = -side
			if grid.terrain.ramps.get(edge+side*2,Vector2i(-1,-1)) != top+side:
				_weight = 1.-smoothstep(_half_run*.67,_half_run,across)
		best = across+absf(along)
		_grade = heading.inverse()*uphill
		_distance = along
	if _grade == Vector3.ZERO: return _last_pose
	# Span projected onto the incline. A wide vehicle can straddle the break
	# sideways, so both the front/rear and left/right contacts contribute.
	var span := absf(_grade.z)*half_span + absf(_grade.x)*half_width
	if absf(_distance) >= _half_run+span:
		_grade = Vector3.ZERO
		return _last_pose
	var low := _height(_distance-span)
	var high := _height(_distance+span)
	var slope := (high-low)/(2.*span)
	var bank := clampf(_grade.x*slope,-.32,.32)
	var normal := Vector3(-bank,1.,-_grade.z*slope).normalized()
	var tilt := Basis(Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP,normal),_weight))
	# At a crest support the belly on the lip instead of sinking through it.
	var mid := (high+low)*.5
	var lip := clampf(_half_run-_distance,-span,span)
	var support := maxf(mid,_height(_distance+lip)-slope*lip)
	var lift := (support-_height(_distance))*_weight
	_last_pose = Transform3D(tilt,Vector3.UP*lift)
	return _last_pose

func _height(distance: float) -> float:
	return RTSTerrain.RISE*clampf(.5+distance/(2.*_half_run),0.,1.)

func wheel_travel(axle: Vector3) -> float:
	if _grade == Vector3.ZERO: return 0.
	var contact := _last_pose * Vector3(axle.x,0,axle.z)
	var road := _height(_distance+contact.dot(_grade))-_height(_distance)
	return clampf((road-contact.y)/_last_pose.basis.y.y,-.135,.09)*_weight
