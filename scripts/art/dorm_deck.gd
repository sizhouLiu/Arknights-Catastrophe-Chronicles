extends Node3D

const CABIN := preload("res://assets/city/dorm_deck.glb")
const PAINT := preload("res://scripts/art/dorm_deck.gdshader")
const DISPLAY := preload("res://scripts/art/telemetry.gdshader")
var lens: Camera3D
var _crane: Node3D
var _chair: Node3D
var _dragging := false
var _offset := Vector2.ZERO
var _pan := Vector2.ZERO
var _zoom := 1.
var _scale := 1.
var _time := 0.

func build(camera: Camera3D) -> void:
	lens = camera
	var paint := ShaderMaterial.new()
	paint.shader = PAINT
	paint.set_shader_parameter("paint",preload("res://assets/city/paint.png"))
	paint.set_shader_parameter("alloy",preload("res://assets/city/alloy_nr.jpg"))
	paint.set_shader_parameter("patina",preload("res://assets/city/stains.jpg"))
	var mist := paint.duplicate() as ShaderMaterial
	mist.set_shader_parameter("exterior",true)
	var room := CABIN.instantiate()
	add_child(room)
	for mesh: MeshInstance3D in room.get_children():
		var outside := mesh.name in [&"Foundry",&"Gantry"]
		mesh.material_override = mist if outside else paint
		if outside: mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crane = room.get_node("Gantry")
	_crane.position = Vector3(-5.82,2.53,-22.)
	_crane.scale = Vector3.ONE*.376
	_chair = room.get_node("Swivel")
	_chair.position = Vector3(-2.34,0,-3.085)
	_chair.rotation.y = -.7
	var cloth := paint.duplicate() as ShaderMaterial
	cloth.set_shader_parameter("cloth",true)
	room.get_node("Curtains").material_override = cloth
	room.get_node("Hatch").scale.y = .925
	_mark("DORM-01",Vector3(-4.216,1.38,1.649),.109,Color("333539"))
	_mark("LIVING  MODULE",Vector3(-4.216,1.252,1.649),.036,Color("44474b"))
	_mark("DECK    /    07",Vector3(-4.085,1.957,1.649),.049,Color("fff5da"))
	_panel(Vector3(-4.063,1.323,1.038),Vector2(.147,.144),PI/2.,0.)
	_panel(Vector3(-1.945,.915,-3.928),Vector2(.311,.185),0.,3.)
	_light(Vector3(-2.09,1.52,-3.97),Color("eef3ff"),.68,3.94,true)
	_light(Vector3(-2.2,2.28,-1.77),Color("fff7ee"),.49,3.7)
	_light(Vector3(-3.33,1.81,.816),Color("fff6ee"),.359,2.29)
	for h in [.821,1.838]:
		_light(Vector3(-3.938,h,-2.34),Color("ffdda9"),.166,.904)
	_light(Vector3(-1.21,1.66,1.52),Color("fffcf9"),.297,2.39)
	_light(Vector3(-.536,1.737,-3.724),Color("ffe4b8"),.146,1.03)
	_frame()

func _mark(text: String, at: Vector3, height: float, tint: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.rotation.y = PI/2.
	label.font_size = 94
	label.pixel_size = height/94.
	label.outline_size = 0
	label.modulate = tint
	add_child(label)

func _panel(at: Vector3, size: Vector2, angle: float, channel: float) -> void:
	var display := MeshInstance3D.new()
	var panel := QuadMesh.new()
	panel.size = size
	display.mesh = panel
	display.position = at
	display.rotation.y = angle
	var surface := ShaderMaterial.new()
	surface.shader = DISPLAY
	surface.set_shader_parameter("channel",channel)
	display.material_override = surface
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(display)

func _light(at: Vector3, tint: Color, energy: float, reach: float, shadows := false) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.shadow_enabled = shadows
	add_child(lamp)

func inspect(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = event.pressed
		elif event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom = maxf(.68,_zoom-.06)
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom = minf(1.09,_zoom+.06)
			if event.button_index == MOUSE_BUTTON_MIDDLE: reset_view()
	elif event is InputEventMouseMotion and _dragging and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_offset = (_offset+event.relative*.003).clamp(Vector2(-.92,-.37),Vector2(.92,.46))

func reset_view() -> void:
	_offset = Vector2.ZERO
	_zoom = 1.
	_dragging = false

func _frame() -> void:
	var eye := Vector3(-.064-absf(_pan.x)*.43,1.26+_pan.y*.64,5.305+minf(0.,_pan.x)*.66)
	lens.look_at_from_position(eye,Vector3(-3.071-_pan.x*.81,.876+_pan.y,-.802),Vector3.UP)
	var screen := get_viewport().get_visible_rect().size
	var factor := maxf(1.,(16./9.)*screen.y/maxf(screen.x,1.))
	lens.fov = rad_to_deg(2.*atan(.318*factor*_scale))

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not lens: return
	_time += delta
	_crane.rotation.y = -.42+.59*sin(_time*.237)
	_chair.rotation.y = -.7+.033*sin(_time*.59)
	_pan = _pan.lerp(_offset,1.-exp(-6.*delta))
	_scale = lerpf(_scale,_zoom,1.-exp(-8.*delta))
	_frame()
