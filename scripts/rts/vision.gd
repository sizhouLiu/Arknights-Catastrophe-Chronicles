class_name RTSVision
extends MeshInstance3D

## Team sight circles share one simulation. Only the player's exploration needs a texture.
var _grid: RTSGridMap
var _sources := {&"player": [], &"enemy": []}
var _low_spans: Array[Array] = []
var _mask: Image
var _history: Image
var _texture: ImageTexture
const SCALE := 3

func setup(grid: RTSGridMap, city := false) -> void:
	_grid = grid
	grid.vision = self
	if grid.terrain:
		mesh = grid.terrain.surface()
		position.y = 0.045
		_prepare_low_spans()
	else:
		var plane := PlaneMesh.new()
		plane.size = Vector2(grid.grid_size) * grid.cell_size
		mesh = plane
		position = grid.map_origin + Vector3(plane.size.x / 2, 0.06, plane.size.y / 2)
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	_mask = Image.create_empty(grid.grid_size.x * SCALE, grid.grid_size.y * SCALE, false, Image.FORMAT_RGBA8)
	_history = _mask.duplicate()
	_history.fill(Color("14171c7e") if city else Color("061122dc"))
	if grid.terrain:
		# Keep the contour legible even before the plateau is scouted.
		for cell in grid.terrain.highlands:
			_history.fill_rect(Rect2i(cell*SCALE,Vector2i.ONE*SCALE),Color("15181d6c") if city else Color("061122cb"))
	_texture = ImageTexture.create_from_image(_history)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _texture
	if city:
		mat.albedo_color = Color(1,1,1,.75)
	material_override = mat

## Cache contiguous low ground per row so low observers never clear raised pixels.
func _prepare_low_spans() -> void:
	for y in _grid.grid_size.y:
		var spans: Array[Vector2i] = []
		var start := 0
		for x in _grid.grid_size.x + 1:
			if x == _grid.grid_size.x or _grid.high(Vector2i(x,y)):
				if x > start:
					spans.append(Vector2i(start*SCALE,x*SCALE))
				start = x+1
		_low_spans.append(spans)

func sees(team: StringName, point: Vector3, flying_target := false) -> bool:
	var raised := not flying_target and _grid.high(_grid.world_to_cell(point))
	var at := Vector2(point.x, point.z)
	for circle: Vector4 in _sources[team]:
		if raised and circle.w == 0.0:
			continue
		if at.distance_squared_to(Vector2(circle.x, circle.y)) <= circle.z * circle.z:
			return true
	return false

func refresh(actors: Array[Node]) -> void:
	for sources in _sources.values():
		sources.clear()
	for actor in actors:
		if actor is RTSDamageable and actor.is_alive():
			var p: Vector3 = actor.global_position
			var elevated: bool = actor.airborne or _grid.high(_grid.world_to_cell(p))
			_sources[actor.faction].append(Vector4(p.x,p.z,actor.sight_range,float(elevated)))
	for actor in actors:
		if actor is RTSDamageable and actor.faction == &"enemy":
			actor.visible = actor.visible_to(&"player")
	_mask.copy_from(_history)
	var origin := Vector2(_grid.map_origin.x, _grid.map_origin.z)
	for circle: Vector4 in _sources[&"player"]:
		var center := (Vector2(circle.x, circle.y) - origin) * SCALE / _grid.cell_size
		var r: float = circle.z * SCALE / _grid.cell_size
		for y in range(maxi(0, floori(center.y - r)), mini(_mask.get_height(), ceili(center.y + r))):
			var half := sqrt(maxf(0, r * r - pow(y + 0.5 - center.y, 2)))
			var left := maxi(0, roundi(center.x - half))
			var right := mini(_mask.get_width(), roundi(center.x + half))
			if circle.w > 0 or not _grid.terrain:
				_reveal(left,right,y)
			else:
				for span: Vector2i in _low_spans[y / SCALE]:
					if span.x >= right:
						break
					if span.y > left:
						_reveal(maxi(left,span.x),mini(right,span.y),y)
	_texture.update(_mask)

func _reveal(left: int, right: int, y: int) -> void:
	if right > left:
		var row := Rect2i(left,y,right-left,1)
		_history.fill_rect(row, Color("0b192982"))
		_mask.fill_rect(row, Color("06112200"))

func fog_texture() -> Texture2D:
	return _texture
