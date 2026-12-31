extends Control

## Strategic relief. Map coordinates are measured on the projected sea-level plane.
signal picked(index: int)

const RELIEF := preload("res://scripts/ui/campaign_relief.gdshader")
const VIEW := Vector2(1280, 720)
const SAFE := Rect2(80, 140, 730, 405)
const POINTS := [Vector2(128, 466), Vector2(247, 297), Vector2(411, 394),
	Vector2(549, 266), Vector2(700, 434), Vector2(774, 185)]
const WAYPOINTS := [Vector2(212, 382), Vector2(333, 330), Vector2(478, 327),
	Vector2(630, 347), Vector2(738, 320)]
const BERTHS := [Vector2(97, 371), Vector2(145, 246), Vector2(495, 492),
	Vector2(455, 208), Vector2(589, 492), Vector2(660, 209)]
const GOLD := Color("ffb444")
const CYAN := Color("69e6e5")
const INK := Color("081319")
const PALE := Color("d6e2e5")

var _view: SubViewport
var _camera: Camera3D
var _noise := FastNoiseLite.new()
var _ship: Node3D
var _titles: Array = []
var _cleared := 0
var _selected := 0
var _hover := -1
var _center := VIEW * 0.5
var _zoom := 1.0
var _button := 0
var _press := Vector2.ZERO
var _start := Vector2.ZERO
var _dragged := false

func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	mouse_exited.connect(_set_hover.bind(-1))
	_view = SubViewport.new()
	_view.size = Vector2i(VIEW)
	_view.own_world_3d = true
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_view)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.far = 4000.0
	_view.add_child(_camera)
	_camera.current = true
	_move(_center)
	_noise.seed = 736
	_noise.frequency = 0.009
	_noise.fractal_octaves = 5
	_build_relief()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 55, 0)
	sun.light_energy = 1.45
	_view.add_child(sun)
	_build_cities()
	_build_ship()

func setup(titles: Array, cleared: int, selected: int) -> void:
	_titles = titles.duplicate()
	_cleared = clampi(cleared, 0, POINTS.size())
	var berth: Vector2 = BERTHS[mini(_cleared, BERTHS.size() - 1)]
	_ship.position = _world(berth, _height(berth) + 7)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	select(selected)

func reset_view() -> void:
	_zoom = 1.0
	_move(VIEW*.5)

func select(index: int) -> void:
	_selected = clampi(index, 0, POINTS.size() - 1)
	var pos := _screen(POINTS[_selected])
	if not SAFE.has_point(pos):
		_move(_center + (pos - SAFE.get_center()) / _zoom)
	queue_redraw()

func _world(p: Vector2, h: float) -> Vector3:
	return Vector3(p.x, h, p.y / 0.8)

func _screen(p: Vector2) -> Vector2:
	return (p - _center) * _zoom + VIEW * 0.5

func _move(to: Vector2) -> void:
	var half := VIEW * 0.5 / _zoom
	_center = to.clamp(half - Vector2(360, 220), VIEW + Vector2(360, 220) - half)
	var target := _world(_center, 0.0)
	_camera.size = VIEW.y / _zoom
	_camera.look_at_from_position(target + Vector3(0, 1440, 1080), target)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func _height(p: Vector2) -> float:
	var n := _noise.get_noise_2dv(p)
	var ridge := absf(p.y - 106 - 0.16 * p.x - 80 * sin(p.x * 0.013) - n * 46)
	var hills := absf(p.y - 636 + 73 * sin(p.x * 0.014) - n * 52)
	var mass := 1.0 - smoothstep(0.0, 148.0, minf(ridge, hills))
	var river := absf(p.x - 342 - 0.17 * p.y - 42 * sin(p.y * 0.016) - n * 22)
	var h := 13 + 19 * n + mass * (108 - 130 * absf(n))
	return maxf(0.0, h * smoothstep(8.0, 49.0, river))

func _build_relief() -> void:
	# One indexed mesh, including a margin beyond all allowed camera positions.
	const COLS := 251
	const ROWS := 161
	var verts := PackedVector3Array()
	var indices := PackedInt32Array()
	for y in ROWS:
		for x in COLS:
			var p := Vector2(x * 8 - 360, y * 8 - 300)
			var i := verts.size()
			verts.append(_world(p, _height(p)))
			if x > 0 and y > 0:
				indices.append_array([i - COLS - 1, i - COLS, i, i - COLS - 1, i, i - 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var relief := MeshInstance3D.new()
	relief.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = RELIEF
	relief.material_override = material
	_view.add_child(relief)

func _build_cities() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 185
	var blocks := MultiMesh.new()
	blocks.transform_format = MultiMesh.TRANSFORM_3D
	blocks.use_colors = true
	blocks.mesh = BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	blocks.mesh.material = mat
	var districts := [Vector2(129, 500), Vector2(295, 269), Vector2(566, 286),
		Vector2(671, 418), Vector2(754, 396), Vector2(803, 202), Vector2(1006, 451)]
	blocks.instance_count = districts.size() * 48
	var i := 0
	for district: Vector2 in districts:
		var angle := rng.randf_range(-0.55, 0.55)
		for j in 48:
			var local := Vector2((j % 8) - 3.5, floori(j / 8.0) - 2.5) * 14
			var p := district + local.rotated(angle)
			var height := rng.randf_range(7, 32) + (24 if j % 13 == 0 else 0)
			var dims := Vector3(rng.randf_range(5, 12), height, rng.randf_range(6, 13))
			var basis := Basis.from_scale(dims).rotated(Vector3.UP, -angle)
			blocks.set_instance_transform(i, Transform3D(basis, _world(p, _height(p) + height * 0.35)))
			blocks.set_instance_color(i, GOLD if j % 17 == 0 else PALE.darkened(rng.randf_range(0.12, 0.5)))
			i += 1
	var city := MultiMeshInstance3D.new()
	city.multimesh = blocks
	_view.add_child(city)

func _build_ship() -> void:
	_ship = Node3D.new()
	_view.add_child(_ship)
	_ship.rotation.y = 0.42
	_ship_part(Vector3.ZERO, Vector3(61, 10, 24), PALE)
	_ship_part(Vector3(0, 6, 0), Vector3(54, 3, 19), INK)
	_ship_part(Vector3(-11, 11, 0), Vector3(15, 10, 11), PALE)
	_ship_part(Vector3(-16, 20, 0), Vector3(2, 14, 2), GOLD)
	_ship_part(Vector3(14, 8, 0), Vector3(20, 1, 4), CYAN)
	for side in [-1, 1]:
		_ship_part(Vector3(0, 1, 13 * side), Vector3(43, 6, 3), GOLD)
		for x in [-19, 0, 19]:
			_ship_part(Vector3(x, -4, 12 * side), Vector3(16, 9, 6), INK)

func _ship_part(offset: Vector3, dims: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dims
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	box.material = mat
	part.mesh = box
	part.position = offset
	_ship.add_child(part)

func _draw() -> void:
	if _view == null:
		return
	draw_texture_rect(_view.get_texture(), Rect2(Vector2.ZERO, VIEW), false)
	if _titles.size() != POINTS.size():
		return
	var font := get_theme_default_font()
	var plume := _screen(Vector2(316, 541))
	draw_string_outline(font, plume - Vector2(37, 0), "污染区  /  II", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, INK)
	draw_string(font, plume - Vector2(37, 0), "污染区  /  II", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("ff9764"))
	var front := mini(_cleared, 5)
	var ship := _screen(BERTHS[front])
	var tag := ship + Vector2(-31, 33)
	draw_rect(Rect2(tag - Vector2(4, 16), Vector2(70, 21)), INK)
	draw_string(font, tag, "▸ 陆行舰", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, CYAN)
	for i in WAYPOINTS.size():
		var a := _screen(POINTS[i])
		var b := _screen(WAYPOINTS[i])
		var c := _screen(POINTS[i + 1])
		draw_polyline([a,b,c], Color("051117da"), 6, true)
		if i < _cleared:
			draw_polyline([a,b,c], CYAN, 2.5, true)
		else:
			var line_color := GOLD if i == _cleared else PALE
			draw_dashed_line(a, b, line_color, 2, 7)
			draw_dashed_line(b, c, line_color, 2, 7)
		var dir := b.direction_to(c)
		draw_colored_polygon([b + dir * 7, b - dir * 5 + dir.orthogonal() * 4, b - dir * 5 - dir.orthogonal() * 4], CYAN if i < _cleared else PALE)
	for i in POINTS.size():
		_draw_pin(i, font)

func _label(i: int) -> Rect2:
	return Rect2((_screen(POINTS[i]) + Vector2(-60, 28)).round(), Vector2(120, 32))

func _draw_pin(i: int, font: Font) -> void:
	var pos := _screen(POINTS[i])
	var active := i == _selected
	var accent := GOLD if active else (CYAN if i <= _cleared else PALE)
	var radius := 19 if active else 15
	if active or _hover == i:
		draw_circle(pos, 26, Color(accent, 0.18))
		for j in 4:
			var a := j * PI / 2
			draw_arc(pos, 25, a - 0.53, a + 0.53, 16, accent, 2.5, true)
	draw_circle(pos, radius, INK)
	draw_circle(pos, radius, accent, false, 2.0, true)
	if i < _cleared:
		draw_polyline([pos + Vector2(-7,0), pos + Vector2(-2,5), pos + Vector2(7,-6)], CYAN, 3, true)
	elif i == _cleared:
		draw_colored_polygon([pos + Vector2(0,-10), pos + Vector2(9,0), pos + Vector2(0,10), pos - Vector2(9,0)], accent)
	else:
		draw_arc(pos + Vector2(0,-2), 4, PI, TAU, 12, accent, 2, true)
		draw_rect(Rect2(pos - Vector2(6,2), Vector2(12,9)), accent)
	var r := _label(i)
	draw_rect(r, GOLD if active else Color("071319ee"))
	if not active:
		draw_rect(r, accent if i == _hover else Color(accent,0.45), false, 1)
	var ink := INK if active else accent
	draw_string(font, r.position + Vector2(6,21), "CC-%02d" % (i+1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
	draw_string(font, r.position + Vector2(50,22), _titles[i], HORIZONTAL_ALIGNMENT_CENTER, 66, 16, INK if active else Color.WHITE)

func _hit(p: Vector2) -> int:
	for i in _titles.size():
		if p.distance_to(_screen(POINTS[i])) <= 28 or _label(i).has_point(p):
			return i
	return -1

func _set_hover(index: int) -> void:
	_hover = index
	mouse_default_cursor_shape = CURSOR_DRAG if _dragged else (CURSOR_POINTING_HAND if index >= 0 else CURSOR_MOVE)
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var delta: Vector2 = event.position - _press
		if _button and (_dragged or delta.length() >= 5):
			_dragged = true
			_move(_start - delta / _zoom)
		_set_hover(-1 if _dragged else _hit(event.position))
	elif event is InputEventMouseButton:
		var key: int = event.button_index
		var p: Vector2 = event.position
		if key in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed and not _button:
			var anchor := p - VIEW * 0.5
			var before := _center + anchor / _zoom
			_zoom = clampf(_zoom * (1.15 if key == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), 0.85, 2.6)
			_move(before - anchor / _zoom)
			_set_hover(_hit(p))
		elif key in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
			if event.pressed and not _button:
				_button = key
				_press = p
				_start = _center
			elif not event.pressed and key == _button:
				var hit := _hit(p)
				var click := not _dragged and key == MOUSE_BUTTON_LEFT and hit >= 0 and hit == _hit(_press)
				_button = 0
				_dragged = false
				_set_hover(hit)
				if click:
					select(hit)
					picked.emit(hit)
