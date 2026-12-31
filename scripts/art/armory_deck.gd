extends Node3D

## A non-combat display bay. The vehicles use the actual battle meshes without
## registering as combatants, using population or attaching attack controllers.
const BAY := preload("res://assets/city/armory_07.glb")
const TANK := preload("res://assets/city/main_tank.glb")
const SCOUT := preload("res://assets/city/scout_8x8.glb")
const UAV := preload("res://assets/city/pigeon_01.glb")
var lens: Camera3D
var _traverse: Node3D
var _rotors: Array[Node3D] = []
var _hover: Node3D
var _lift: Node3D
var _t := 0.0
var _pan := Vector2.ZERO
var _offset := Vector2.ZERO
var _distance := 1.0
var _zoom := 1.0
var _dragging := false
var _body := ShaderMaterial.new()
var _pigeon := ShaderMaterial.new()

func build(camera: Camera3D) -> void:
	lens = camera
	var model := BAY.instantiate()
	add_child(model)
	var steel := ShaderMaterial.new()
	steel.shader = preload("res://scripts/art/bridge_window.gdshader")
	steel.set_shader_parameter("paint",preload("res://assets/city/paint.png"))
	steel.set_shader_parameter("alloy",preload("res://assets/city/alloy_nr.jpg"))
	steel.set_shader_parameter("patina",preload("res://assets/city/stains.jpg"))
	for piece in model.get_children(): piece.material_override = steel
	_body.shader = preload("res://scripts/art/tank_armor.gdshader")
	_pigeon.shader = preload("res://scripts/art/pigeon.gdshader")
	_lift = model.get_node("Hoist")
	_lift.position = Vector3(-3.88,4.13,-3.65)
	var plate: MeshInstance3D = model.get_node("Sign")
	# Side bay markers hang at the top of the openings; rear marker above the lift.
	var signs := [Vector3(-6.88,3.50,.43),Vector3(0,2.8,-11.39),Vector3(6.88,3.50,.43)]
	for i in 3:
		var sign_board := MeshInstance3D.new()
		sign_board.mesh = plate.mesh
		sign_board.material_override = steel
		add_child(sign_board)
		sign_board.position = signs[i]
		sign_board.rotation.y = [.27,0.,-.27][i]
		if i!=1: sign_board.scale=Vector3(.69,.85,.86)
		_mark(sign_board,"0%d"%(i+1),Vector3(-2.04,0,.22),.76)
		_mark(sign_board,["主战坦克区","无人机库","突击车区"][i],Vector3(.25,.127,.22),.43)
		_mark(sign_board,["MAIN BATTLE TANK","UAV  HANGAR","ASSAULT VEHICLES"][i],Vector3(.25,-.295,.22),.191)
	plate.hide()
	var crate: MeshInstance3D = model.get_node("Cargo")
	crate.hide()
	for i in 9:
		var item := MeshInstance3D.new()
		item.mesh = crate.mesh
		item.material_override = steel
		item.position = [Vector3(-5.92,.327,3.63), Vector3(-7.41,.327,3.65),Vector3(-7.41,1.08,3.65),Vector3(-3.16,.02,6.23),Vector3(-7.34,.33,4.59),Vector3(4.93,.33,3.19),Vector3(-3.28,.02,-7.),Vector3(3.46,.02,-5.95),Vector3(-5.29,.33,-9.73)][i]
		add_child(item)
	model.get_node("Research").position.x = .48
	var display := MeshInstance3D.new()
	var screen := QuadMesh.new()
	screen.size = Vector2(2.41,1.311)
	display.mesh = screen
	display.position = Vector3(2.363,2.362,6.001)
	var circuit := ShaderMaterial.new()
	circuit.shader = preload("res://scripts/art/telemetry.gdshader")
	circuit.set_shader_parameter("channel",2.)
	display.material_override = circuit
	add_child(display)
	_mark(self,"04    研发与检修中心",Vector3(3.02,1.456,7.02),.243,Color.WHITE)
	_mark(self,"RESEARCH   /   MAINTENANCE",Vector3(3.02,1.254,7.02),.086,Color("c0c9ca"))
	for i in 3:
		var tank := _vehicle(TANK,Vector3(-6.25,.339,.61-i*4.36),-1.93,1.05)
		if i==0: _traverse = tank.get_node("Hull/Turret")
		_vehicle(SCOUT,Vector3(6.31,.34,1.04-4.11*i),-2.63,1.20)
		_vehicle(SCOUT,Vector3(9.43,.34,-.64-4.11*i),-2.68,1.2)
	for i in 4:
		var drone := _vehicle(UAV,Vector3(0,1.55,2.22-i*3.58),PI,1.12)
		if i==0:
			_hover = drone
			for part in ["FrontL","FrontR","RearL","RearR"]:
				_rotors.append(drone.get_node("Root/Airframe/"+part))
	for x in [-6.3,0.,6.3]:
		for z in [1.9,-5.48]:
			var key := OmniLight3D.new()
			key.position = Vector3(x,4.01,z)
			key.light_color = Color("eef0ee")
			key.light_energy = 1.38
			key.omni_range = 6.75
			add_child(key)
	_update_camera()

func _mark(parent: Node,caption: String,at: Vector3,height: float,ink := Color("303235")) -> void:
	var title := Label3D.new()
	title.text = caption
	title.font_size = 96
	title.pixel_size = height/96.
	title.outline_size = 0
	title.position = at
	title.modulate = ink
	parent.add_child(title)

func _vehicle(scene: PackedScene, at: Vector3, angle: float, factor: float) -> Node3D:
	var unit := scene.instantiate() as Node3D
	add_child(unit)
	unit.position = at
	unit.rotation.y = angle
	unit.scale = Vector3.ONE*factor
	for part in unit.find_children("*","MeshInstance3D",true,false):
		part.material_override = _pigeon if scene==UAV else _body
		if part.name in [&"Fault",&"Muzzle",&"Impact"]: part.hide()
	return unit

func inspect(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT: _dragging = event.pressed
		if event.pressed:
			if event.button_index==MOUSE_BUTTON_WHEEL_UP: _zoom=maxf(.62,_zoom-.065)
			if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: _zoom=minf(1.11,_zoom+.065)
			if event.button_index==MOUSE_BUTTON_MIDDLE:
				_zoom=1.
				_offset=Vector2.ZERO
	elif event is InputEventMouseMotion and _dragging and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_offset=(_offset-event.relative*.009).clamp(Vector2(-5.3,-.68),Vector2(5.3,.74))

func _update_camera() -> void:
	var eye := Vector3(_pan.x*.65,5.37+_pan.y,14.13)
	lens.look_at_from_position(eye,Vector3(_pan.x,1.04+_pan.y,-1.47),Vector3.UP)
	var viewport := get_viewport().get_visible_rect().size
	lens.fov = rad_to_deg(2.*atan(tan(deg_to_rad(22.3))*_distance*maxf(1.,(16./9.)*viewport.y/viewport.x)))

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_t += delta
	_pan = _pan.lerp(_offset,1.-exp(-5.*delta))
	_distance = lerpf(_distance,_zoom,1.-exp(-6.*delta))
	_update_camera()
	_traverse.rotation.y = .25*sin(_t*.52)
	_lift.position.z = -3.7+1.6*sin(_t*.46)
	_hover.position.y = 1.635+.073*sin(_t*2.)
	for i in _rotors.size(): _rotors[i].rotation.y = _t*(11. if i in [0,3] else -11.)
