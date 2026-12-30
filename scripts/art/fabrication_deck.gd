extends Node3D

const MODEL := preload("res://assets/city/fabrication_02.glb")
const COATING := preload("res://scripts/art/bridge_window.gdshader")
const DISPLAY := preload("res://scripts/art/telemetry.gdshader")
const UPPER := 1.54
const FORE := 1.34
const BED := Vector3(.78,0,1.20)
const SHOULDER := Vector3(2.38,2.32,.32)
var lens: Camera3D
var _clock := 0.
var _upper: Node3D
var _fore: Node3D
var _torch: Node3D
var _gantry: Node3D
var _arc: OmniLight3D
var _glow := Sprite3D.new()
var _sparks := MultiMesh.new()
var _pan := Vector2.ZERO
var _target := Vector2.ZERO
var _zoom := 1.
var _distance := 1.

func build(camera: Camera3D) -> void:
	lens = camera
	var material := ShaderMaterial.new()
	material.shader = COATING
	material.set_shader_parameter("paint",preload("res://assets/city/paint.png"))
	material.set_shader_parameter("alloy",preload("res://assets/city/alloy_nr.jpg"))
	material.set_shader_parameter("patina",preload("res://assets/city/stains.jpg"))
	var mist := material.duplicate() as ShaderMaterial
	mist.set_shader_parameter("outside",true)
	var bay := MODEL.instantiate()
	add_child(bay)
	for mesh: MeshInstance3D in bay.get_children():
		var far := mesh.name in [&"Foundry",&"Gantry"]
		mesh.material_override = mist if far else material
		if far: mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gantry = bay.get_node("Gantry")
	_gantry.position = Vector3(-7.84,4.47,-15.)
	bay.get_node("Workcell").position = BED
	bay.get_node("Column").position = Vector3(SHOULDER.x,0,SHOULDER.z)
	_upper = bay.get_node("Upper")
	_fore = bay.get_node("Forearm")
	_torch = bay.get_node("Torch")
	var door: Node3D = bay.get_node("Door")
	door.position = Vector3(-4.39,.72,-2.14)
	door.rotation.y = .51
	_mark(door,"02",Vector3(0,2.066,.256),.5)
	_mark(door,"FABRICATION",Vector3(0,1.68,.256),.143)
	_mark(door,"BAY",Vector3(0,1.48,.256),.121)
	_mark(bay,"02",Vector3(-1.33,3.34,-2.652),.35)
	_mark(bay,"ASSEMBLY",Vector3(-1.33,3.05,-2.652),.105)
	_mark(bay,"MANUFACTURE",BED+Vector3(0,.539,1.235),.092)
	var terminal: MeshInstance3D = bay.get_node("Terminal")
	var display: MeshInstance3D = bay.get_node("Scope")
	var crate: MeshInstance3D = bay.get_node("Cargo")
	terminal.hide()
	display.hide()
	crate.hide()
	for i in 3:
		var console := _copy(terminal,[Vector3(-1.33,0,2.38),Vector3(2.96,0,1.49),Vector3(-3.35,.73,-4.21)][i])
		console.rotation.y = [.25,-.64,.45][i]
		var screen := _copy(display,Vector3.ZERO)
		screen.reparent(console,false)
		screen.position = Vector3(0,1.762,-.203)
		screen.rotation.x = -.19
		screen.scale = Vector3.ONE*1.13
		var face := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(.872,.542)
		face.mesh = quad
		face.position.z = .109
		var readout := ShaderMaterial.new()
		readout.shader = DISPLAY
		readout.set_shader_parameter("channel",float(i+1))
		face.material_override = readout
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		screen.add_child(face)
	for pos in [Vector3(-3.68,.01,2.36),Vector3(-3.91,.01,1.39),Vector3(-.21,.745,-2.45),Vector3(-.21,1.49,-2.45),Vector3(1.22,.75,-3.13),Vector3(4.87,.0,3.12)]:
		_copy(crate,pos)
	_lamp(Vector3(-3.43,3.55,-1.021),1.36,4.86,Color("f6faff"))
	_lamp(Vector3(.4,3.82,1.57),1.05,4.94,Color("fff6ee"))
	_lamp(Vector3(1.8,2.51,-3.79),1.5,6.65,Color("eef6ff"))
	_arc = _lamp(BED+Vector3.UP*1.6,2.,1.66,Color("ff9d44"))
	var spot := GradientTexture2D.new()
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(.5,.5)
	spot.fill_to = Vector2(1.,.5)
	spot.gradient = Gradient.new()
	spot.gradient.offsets = PackedFloat32Array([0.,.09,.29,1.])
	spot.gradient.colors = PackedColorArray([Color.WHITE,Color("fff197"),Color("ff842d7d"),Color("ff741200")])
	_glow.texture = spot
	_glow.pixel_size = .53/spot.width
	_glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glow)
	var ember := BoxMesh.new()
	ember.size = Vector3(.014,.014,.092)
	var heat := StandardMaterial3D.new()
	heat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	heat.albedo_color = Color("ffdb77")
	ember.material = heat
	_sparks.transform_format = MultiMesh.TRANSFORM_3D
	_sparks.mesh = ember
	_sparks.instance_count = 18
	var sparks := MultiMeshInstance3D.new()
	sparks.multimesh = _sparks
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sparks)
	_process(0.)

func _copy(template: MeshInstance3D, at: Vector3) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = template.mesh
	mesh.material_override = template.material_override
	mesh.position = at
	add_child(mesh)
	return mesh

func _mark(parent: Node3D, text: String, at: Vector3, height: float) -> void:
	var label := Label3D.new()
	label.font_size = 96
	label.pixel_size = height/96.
	label.modulate = Color("25272a")
	label.outline_size = 0
	label.text = text
	label.position = at
	parent.add_child(label)

func _lamp(at: Vector3, energy: float, radius: float, tint: Color) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.omni_range = radius
	add_child(lamp)
	return lamp

func inspect(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_MIDDLE:
				_target = Vector2.ZERO
				_zoom = 1.
			MOUSE_BUTTON_WHEEL_UP: _zoom = maxf(.65,_zoom-.06)
			MOUSE_BUTTON_WHEEL_DOWN: _zoom = minf(1.07,_zoom+.06)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_target = (_target+event.relative*.003).clamp(Vector2(-1.6,-.47),Vector2(1.43,1.17))

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_clock += delta
	_pan = _pan.lerp(_target,1.-exp(-6.*delta))
	_distance = lerpf(_distance,_zoom,1.-exp(-6.*delta))
	var target := Vector3(.38,1.91,.83)
	var eye := target + Vector3(2.90+_pan.x,1.14+_pan.y,6.21)*_distance
	lens.look_at_from_position(eye,target,Vector3.UP)
	var screen := get_viewport().get_visible_rect().size
	lens.fov = rad_to_deg(2.*atan(.387*maxf(1.,16.*screen.y/(9.*screen.x))))
	_gantry.rotation.y = sin(_clock*.32)*.55
	# Analytic two-link elbow: sweep the plate, lift the torch on the return pass.
	var t := _clock*.92+1.23
	var raised := smoothstep(.63,.97,cos(t))
	var tip := BED+Vector3(-.407+.314*cos(t),1.476+raised*.35,.39*sin(t))
	var wrist := tip+Vector3.UP*.625
	var line := wrist-SHOULDER
	var flat := Vector3(line.x,0,line.z).normalized()
	var axis := flat.cross(Vector3.UP)
	var d := line.length()
	var angle := atan2(line.y,Vector2(line.x,line.z).length())+acos(clampf((UPPER*UPPER+d*d-FORE*FORE)/(2.*UPPER*d),-1.,1.))
	var upper := flat*cos(angle)+Vector3.UP*sin(angle)
	var elbow := SHOULDER+upper*UPPER
	var fore := (wrist-elbow).normalized()
	_upper.transform = Transform3D(Basis(upper,axis.cross(upper),axis),SHOULDER)
	_fore.transform = Transform3D(Basis(fore,axis.cross(fore),axis),elbow)
	_torch.transform = Transform3D(Basis(flat,Vector3.UP,axis),wrist)
	_arc.position = tip+Vector3.UP*.091
	_arc.light_energy = (1.-raised)*(2.61+.85*sin(_clock*66.))
	_glow.position = tip+Vector3(0,.041,.067)
	_glow.modulate.a = (1.-raised)*(.82+.18*cos(_clock*48.))
	_sparks.visible_instance_count = 18 if raised<.12 else 0
	for i in _sparks.visible_instance_count:
		var age := fmod(_clock*3.7+i*.134,1.)
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var trail := dir*.54+Vector3.UP*(.78-1.56*age)
		var pos := tip+dir*age*.54+Vector3.UP*(.78*age*(1.-age))
		_sparks.set_instance_transform(i,Transform3D(Basis.looking_at(trail,Vector3.UP).scaled(Vector3.ONE*(1.-age*.85)),pos))
