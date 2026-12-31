extends Node3D

const LIBRARY := preload("res://assets/city/bridge_07.glb")
const ORRERY := preload("res://scripts/ui/deck_projection.gd")
const DISPLAY := preload("res://scripts/art/telemetry.gdshader")
const PAINT := preload("res://scripts/art/bridge_window.gdshader")
var lens: Camera3D
var emitter := ORRERY.new()
var table: Node3D
var _crane: Node3D
var _scanner: Node3D
var _door: Node3D
var _cursor := Vector2.ZERO
var _pan := Vector2.ZERO
var _time := 0.
var _dragging := false
var _offset := Vector2.ZERO
var _zoom := 1.
var _range := 1.
var _interior := ShaderMaterial.new()

func build(camera: Camera3D) -> void:
	lens = camera
	_interior.shader = PAINT
	_interior.set_shader_parameter("paint",preload("res://assets/city/paint.png"))
	_interior.set_shader_parameter("alloy",preload("res://assets/city/alloy_nr.jpg"))
	_interior.set_shader_parameter("patina",preload("res://assets/city/stains.jpg"))
	var distant := _interior.duplicate() as ShaderMaterial
	distant.set_shader_parameter("outside",true)
	var set_model := LIBRARY.instantiate()
	add_child(set_model)
	for mesh: MeshInstance3D in set_model.get_children():
		var outside := mesh.name in [&"Foundry",&"Gantry"]
		mesh.material_override = distant if outside else _interior
		if outside: mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	table = set_model.get_node("Plotter")
	table.position = Vector3(-.63,0,1.49)
	table.rotation.y = -.215
	_screen(table,Vector3(0,1.234,0),Vector2(2.25,1.386),0,true)
	table.add_child(emitter)
	emitter.position.y = 1.74
	_engrave(table,"RHODES   /   07", Vector3(0,1.054,.991),.058,Color("2e3436"))
	_door = set_model.get_node("Bulkhead")
	_engrave(_door,"01",Vector3(-3.79,2.46,-.343),.43,Color("303437"))
	_engrave(_door,"BRIDGE",Vector3(-3.79,2.117,-.343),.124,Color("32373a"))
	_engrave(_door,"CONTROL   /   07",Vector3(-3.646,3.116,-.19),.067,Color("efeee6"))
	_crane = set_model.get_node("Gantry")
	_crane.position = Vector3(4.4,4.25,-13.)
	_scanner = Node3D.new()
	_scanner.position = Vector3(0,2.52,-2.54)
	add_child(_scanner)
	var screen_template := set_model.get_node("Display") as MeshInstance3D
	var channel := 0
	for i in [-1,0,1]:
		var item := _monitor(screen_template,_scanner,channel)
		item.position = Vector3(.96*i,0,.14*abs(i))
		item.rotation = Vector3(-.17,-.36*i,-.07*i)
		channel+=1
	for p in [Vector3(2.06,1.84,-.84),Vector3(4.93,2.65,-3.43),Vector3(6.23,2.65,-3.43)]:
		var item := _monitor(screen_template,self,channel)
		item.position = p
		item.rotation = Vector3(-.125,-.16*signf(p.x),0)
		item.scale = Vector3.ONE*1.23
		channel+=1
	screen_template.hide()
	# The hoist mast and shuttling counterweights are outside the observation windows.
	var support := MeshInstance3D.new()
	var column := CylinderMesh.new()
	column.top_radius = .235
	column.bottom_radius = .33
	column.height = 13.3
	support.mesh = column
	support.position = Vector3(4.4,-1.5,-13.)
	var steel := StandardMaterial3D.new()
	steel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steel.albedo_color = Color("7d848a")
	support.material_override = steel
	support.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(support)
	_update_camera()

func _engrave(parent: Node3D,caption: String, at: Vector3, height: float, color: Color) -> void:
	var plate := Label3D.new()
	plate.text = caption
	plate.position = at
	plate.font_size = 100
	plate.pixel_size = height/100.
	plate.outline_size = 0
	plate.modulate = color
	parent.add_child(plate)

func _monitor(template: MeshInstance3D,parent: Node3D,id: int) -> MeshInstance3D:
	var monitor := MeshInstance3D.new()
	monitor.mesh = template.mesh
	monitor.material_override = _interior
	parent.add_child(monitor)
	_screen(monitor,Vector3(0,0,.107),Vector2(.871,.543),id)
	return monitor

func _screen(parent: Node3D,at: Vector3,dimensions: Vector2,id: int,horizontal := false) -> void:
	var mesh := QuadMesh.new()
	mesh.size = dimensions
	var surface := ShaderMaterial.new()
	surface.shader = DISPLAY
	surface.set_shader_parameter("channel",float(id))
	surface.set_shader_parameter("tabletop",horizontal)
	var panel := MeshInstance3D.new()
	panel.mesh = mesh
	panel.position = at
	panel.rotation.x = -PI*.5 if horizontal else 0.
	panel.material_override = surface
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(panel)

func inspect(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = event.pressed
		elif event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom = maxf(.84,_zoom-.045)
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom = minf(1.08,_zoom+.045)
			if event.button_index == MOUSE_BUTTON_MIDDLE: reset_view()
	elif event is InputEventMouseMotion:
		_cursor = (event.position/get_viewport().get_visible_rect().size-Vector2(.5,.5)).limit_length(.62)
		if _dragging and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_offset = (_offset+event.relative*.0028).clamp(Vector2(-.87,-.26),Vector2(.87,.32))

func reset_view() -> void:
	_zoom = 1.
	_offset = Vector2.ZERO
	_dragging = false

func _update_camera() -> void:
	var target := Vector3(.02,1.58,0)
	var eye := Vector3(_pan.x,2.34+_pan.y,5.97*_range)
	lens.look_at_from_position(eye,target,Vector3.UP)
	var screen := get_viewport().get_visible_rect().size
	var factor := maxf(1.,(16./9.)*screen.y/maxf(screen.x,1.))
	lens.fov = rad_to_deg(2.*atan(tan(deg_to_rad(24.))*factor))

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_time += delta
	_crane.rotation.y = -.34+.47*sin(_time*.26)
	_scanner.rotation.y = sin(_time*.48)*.185
	_scanner.rotation.x = .06*sin(_time*.64)
	var drift := Vector2(.052*sin(_time*.36),.014*sin(_time*.71))
	_pan = _pan.lerp(_offset+_cursor*.23+drift,1.-exp(-4.*delta))
	_range = lerpf(_range,_zoom,1.-exp(-7.*delta))
	_update_camera()
