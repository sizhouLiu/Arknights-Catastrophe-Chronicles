extends Node3D

## Presentation only. No combat units, saved state or global environment changes.
const OperatorModel := preload("res://scripts/art/operator_model.gd")
const COMPARTMENTS := {
	"armory": preload("res://scripts/art/armory_deck.gd"),
	"power": preload("res://scripts/art/power_deck.gd"),
	"dorm": preload("res://scripts/art/dorm_deck.gd")
}
const SHIP := preload("res://assets/city/kestrel_07.glb")
const TRIM := [0xffc653, 0xff8251, 0x62baff, 0x63e3ed, 0xc699ef, 0x58ebae, 0xf479bb]
const INK := 0x192331
const SLATE := 0x364452
const STEEL := 0x627889
const WHITE := 0xd8ded9
const RUST := 0xe76b32
const GOLD := 0xffbd53
const ICE := 0x86e5ff
const GLOW := 0x1000000

var _area := ""
var _set: Node3D
var _lens: Camera3D
var _batch := {}
var _paint := ShaderMaterial.new()
var _bulb := StandardMaterial3D.new()
var _actor: OperatorModel
var _role := -1
var bridge_scene: Node3D

func _ready() -> void:
	_paint.shader = preload("res://scripts/art/ship_panels.gdshader")
	_paint.set_shader_parameter("patina", preload("res://assets/city/alloy.jpg"))
	_paint.set_shader_parameter("brushed", preload("res://assets/city/alloy_nr.jpg"))
	_bulb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bulb.vertex_color_use_as_albedo = true
	_lens = Camera3D.new()
	_lens.environment = Environment.new()
	_lens.environment.background_mode = Environment.BG_COLOR
	_lens.environment.background_color = Color("152337")
	_lens.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_lens.environment.ambient_light_color = Color("b9c9e8")
	_lens.environment.ambient_light_energy = .41
	add_child(_lens)
	get_viewport().size_changed.connect(_frame_room)

func show_area(id: String, operator_index: int = 0, number := 0) -> void:
	_lens.make_current()
	var role := clampi(operator_index, 0, TRIM.size() - 1)
	var portrait := id == "crew"
	if _set and _area == id:
		if portrait and (role != _role or _actor.number != number):
			_portrait(role,number)
		return
	if _set:
		_set.free()
	_actor = null
	bridge_scene = null
	_set = Node3D.new()
	_set.name = id
	add_child(_set)
	_area = id
	_lens.environment.background_color = Color("152337")
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-46, -34, 0)
	key.light_color = Color("fff0d6") if portrait else Color("eeeef0")
	key.light_energy = .81 if portrait else (.90 if id == "ship" else .62)
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 55 if id == "ship" else 18
	_set.add_child(key)
	if id == "home":
		_bridge(true)
	elif portrait:
		_bridge(false)
		_portrait(role,number)
	elif COMPARTMENTS.has(id):
		bridge_scene = COMPARTMENTS[id].new()
		_set.add_child(bridge_scene)
		bridge_scene.build(_lens)
	elif id == "ship":
		_exterior()
	else:
		_cabin(id)
	_frame_room()
	_flush()

func _camera(eye: Vector3, target: Vector3, angle: float) -> void:
	_lens.fov = angle
	_lens.position = eye
	_lens.look_at(to_global(target))

func _light(p: Vector3, tint: int, energy: float, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = p
	lamp.light_color = Color.hex((tint << 8) | 255)
	if _area != "crew":
		lamp.light_color = lamp.light_color.lerp(Color("edf1f3"),.8)
	lamp.light_energy = energy if _area == "crew" else energy*.43
	lamp.omni_range = reach
	lamp.omni_attenuation = .78
	_set.add_child(lamp)
	return lamp

# Per-instance paint keeps the fixed set dressing to at most four draw batches.
func _part(p: Vector3, size: Vector3, tint: int, rot := Vector3.ZERO, round_part := false) -> void:
	var group := int(round_part) + (2 if tint & GLOW else 0)
	if not _batch.has(group):
		_batch[group] = []
	var color := Color.hex(((tint & 0xffffff) << 8) | 255)
	if _area != "crew":
		var gray := color.get_luminance()
		var yellow := (tint & 0xffffff) == GOLD
		color = color.lerp(Color(gray*.99,gray,gray*1.012),.25 if yellow else .79)
		if (tint & 0xffffff) == STEEL: color = Color("aaaead")
		if (tint & 0xffffff) == SLATE: color = Color("5f6264")
	_batch[group].append([Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), p), color.srgb_to_linear()])

func _cyl(x: float, y: float, z: float, diameter: float, height: float, tint: int, rot := Vector3.ZERO) -> void:
	_part(Vector3(x,y,z), Vector3(diameter,height,diameter), tint, rot, true)

func _box(x: float, y: float, z: float, w: float, h: float, d: float, tint: int, tilt := 0.0) -> void:
	_part(Vector3(x,y,z), Vector3(w,h,d), tint, Vector3(0,0,tilt))

func _flush() -> void:
	for group: int in _batch:
		var pieces: Array = _batch[group]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		if group & 1:
			var barrel := CylinderMesh.new()
			barrel.height = 1.0
			barrel.radial_segments = 24
			barrel.rings = 1
			batch.mesh = barrel
		else:
			batch.mesh = BoxMesh.new()
		batch.instance_count = pieces.size()
		for i in pieces.size():
			batch.set_instance_transform(i, pieces[i][0])
			batch.set_instance_color(i, pieces[i][1])
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		node.material_override = _bulb if group & 2 else _paint
		if group & 2:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_set.add_child(node)
	_batch.clear()

func _cycle(node: Node, property: String, a: float, b: float, seconds: float) -> void:
	var tween := node.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(node, property, b, seconds).from(a)
	tween.tween_property(node, property, a, seconds)

func _sign(text: String, p: Vector3, size: float, tint := WHITE) -> void:
	var signboard := Label3D.new()
	signboard.text = text
	signboard.font_size = 84
	signboard.pixel_size = size / 84.0
	signboard.outline_size = 0
	signboard.modulate = Color.hex((tint << 8) | 255)
	signboard.position = p
	_set.add_child(signboard)

func _sky(z: float, y: float, width: float, sun: Vector2) -> void:
	var sky := MeshInstance3D.new()
	var screen := QuadMesh.new()
	screen.size = Vector2(width, width * .5)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/art/ship_horizon.gdshader")
	mat.set_shader_parameter("clouds", preload("res://assets/city/stains.jpg"))
	mat.set_shader_parameter("sun", sun)
	screen.material = mat
	sky.mesh = screen
	sky.position = Vector3(0,y,z)
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_set.add_child(sky)

func _portrait(role: int, number: int) -> void:
	if _actor:
		_actor.free()
	_role = role
	_actor = OperatorModel.new()
	_set.add_child(_actor)
	if number == 0:
		number = OperatorModel.GROUPS.values()[role][0]
	_actor.setup(number,1.57)
	_actor.position = Vector3(-.60,.14,0)
	var heading := -.12 if number == OperatorModel.QUAD else .18
	_cycle(_actor, "rotation:y",heading-.065,heading+.065,4.7)
	var rim := _light(Vector3(-1.1,1.8,-1.05),TRIM[role],.72,2.4)
	rim.reparent(_actor)

func _frame_room() -> void:
	if bridge_scene or _area.is_empty(): return
	var viewport := get_viewport().get_visible_rect().size
	var factor := maxf(1.0, (16.0 / 9.0) * viewport.y / maxf(1.0, viewport.x))
	var base_fov := 28.5 if _area=="crew" else (31. if _area=="ship" else 36.)
	_lens.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(base_fov*.5))*factor))

func _bridge(home: bool) -> void:
	if home:
		_lens.environment.background_color = Color("f4f6f8")
		bridge_scene = preload("res://scripts/art/command_deck.gd").new()
		_set.add_child(bridge_scene)
		bridge_scene.build(_lens)
		_light(Vector3(-.3,3.22,-2.69),0xe8f7ff,3.8,8.)
		_light(Vector3(-3.7,3.,1.61),0xffefcf,2.1,5.)
		_light(Vector3(.7,3.15,2.57),0xfff8e9,1.43,4.35)
		_light(Vector3(3.9,3.2,-1.4),0xffffff,2.,5.4)
		return
	_camera(Vector3(0,1.15,4.35), Vector3(0,.88,0), 28.5)
	_light(Vector3(.5,2.4,1.3), 0xc9eaff, .66, 3.8)
	_box(0,-.08,-1,15,.16,9,SLATE)
	_box(0,1.6,-3.3,12,5,.25,INK)
	for i in range(-5,6):
		_box(i,1.65,-3,.96,4,.22,SLATE,-.16)
		_box(i,2.46,-2.87,.94,.18,.04,STEEL,-.16)
		_box(i+.14,2.49,-2.839,.56,.035,.038,ICE|GLOW)
	for i in 48:
		var a := TAU*i/48.0
		_box(-1.08+cos(a)*1.24,1.53+sin(a)*1.24,-2.48,.125 if i%4==0 else .045,.019,.025,ICE|GLOW,a)
	_sign("07", Vector3(.66,1.78,-2.75),.7,STEEL)
	_sign("PERSONNEL  /  BAY",Vector3(.66,1.43,-2.75),.075)
	_light(Vector3(-1,1.44,-1.96),ICE,2.6,3.8)

func _exterior() -> void:
	_camera(Vector3(3.36,10.2,29.8),Vector3(3.36,2.35,0),31)
	_sky(-48,-4,98,Vector2(.34,.43))
	var ship := SHIP.instantiate() as Node3D
	_set.add_child(ship)
	_cycle(ship,"rotation:y",.51,.64,13)
	var contact := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(18,11)
	var shadow := ShaderMaterial.new()
	shadow.shader = preload("res://scripts/art/contact.gdshader")
	plane.material = shadow
	contact.mesh = plane
	contact.position.y = .022
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ship.add_child(contact)
	_box(0,-.2,5,80,.4,34,STEEL)
	for i in range(-8,9):
		_box(i*3.25,.003,5,.038,.006,34,SLATE)
		_box(i*3.25,.006,9,1.65,.008,.1,GOLD)
		_box(i*3.25,.6,-11,.09,1.2,.09,INK)
		_box(i*3.25,1.25,-11,.16,.17,.16,GOLD|GLOW)
	for i in range(-3,6):
		_box(0,.004,i*3.25,80,.008,.034,SLATE)
	_box(0,.97,-11,80,.09,.09,INK)
	_light(Vector3(-6,6,6),0xfbd697,4,10)
	_light(Vector3(4,4,-5),ICE,6,12)

func _console(x: float, z: float, y: float) -> void:
	_box(x,y*.5,z,1.1,y,.58,SLATE)
	_box(x,y,z,1.32,.08,.77,INK)
	_box(x,y+.27,z-.14,1.14,.52,.11,INK)
	_box(x,y+.27,z-.075,1.055,.438,.024,0x184066|GLOW)
	for i in 9:
		var h := .08 + .19 * absf(sin(i*1.72+x))
		_box(x-.41+i*.061,y+.11+h*.5,z-.054,.041,h,.01,ICE|GLOW)
	for i in 5:
		_box(x+.31,y+.38-i*.058,z-.054,.23-.03*(i%3),.015,.01,WHITE|GLOW)
		_box(x-.42+i*.08,y+.05,z+.19,.058,.032,.092,(GOLD if i==0 else STEEL)|GLOW)

func _cabin(id: String) -> void:
	var zone: Array = {
		"factory":["F  /  04     ASSEMBLY",0xff732e], "manufacture":["M  /  05     SYNTHESIS",0x55ffb9],
		"trade":["T  /  06     LOGISTICS",GOLD], "training":["R  /  07     RANGE",0xff5252]
	}.get(id,["07     SERVICE",ICE])
	var accent: int = zone[1]
	_camera(Vector3(3.02,4.22,9.7),Vector3(1.13,1.6,0),36)
	_box(0,-.14,0,22,.24,16,INK)
	for i in range(-6,7):
		for j in range(-2,4):
			_box(i*1.52,0,j*1.52,1.5,.04,1.5,SLATE if j!=1 else STEEL)
		_box(i*1.52,2.62,-3.89,1.49,5.27,.24,SLATE)
		_box(i*1.52,1.54,-3.7,1.38,2.73,.11,STEEL)
		_box(i*1.52,1.01,-3.63,1.39,.24,.05,SLATE)
		_box(i*1.52,3.13,-3.66,1.39,.047,.05,accent|GLOW)
		for j in 5:
			_box(i*1.52-.36,2.17+j*.09,-3.62,.45,.041,.045,INK)
	for i in range(-3,4):
		var x := i*3.04 + .76
		_box(x,2.5,-3.45,.24,5,.38,INK)
		_box(x,.7,-3.38,.41,1.4,.48,SLATE)
		_box(x,1.27,-3.124,.37,.12,.04,accent)
		_box(x,4.29,-3.33,.26,2.4,.37,STEEL,-.71)
		_box(x,4.77,-1,.21,.23,5.4,INK)
		_box(x,4.63,-1,.091,.052,3,WHITE|GLOW)
	for i in 3:
		_cyl(0,4.1+i*.21,-3.49,.167,20,STEEL if i!=1 else accent,Vector3(0,0,PI/2))
	_box(-1.03,3.55,-3.05,4.4,.67,.24,INK)
	_sign(zone[0],Vector3(-1.03,3.55,-2.91),.34)
	for i in range(-18,19):
		_box(i*.42,.026,2.46,.21,.009,.14,accent)
	_box(0,.027,2.29,18,.01,.036,WHITE)
	_light(Vector3(-1.7,3.5,1.4),0xffead0,3.6,6.8)
	var pulse := _light(Vector3(0,1.78,-1.7),accent,4.1,5.2)
	_cycle(pulse,"light_energy",1.45,2.02,2.5)
	match id:
		"factory": _factory()
		"manufacture": _manufacture(accent)
		"trade": _trade()
		"training": _training()

func _factory() -> void:
	for x in [-2.4,1.95]:
		_cyl(x,.32,-1.48,1.18,.61,SLATE)
		_cyl(x,.67,-1.48,1.02,.16,RUST)
		var sign_x := signf(x)
		_box(x+sign_x*.29,1.55,-1.48,.41,1.93,.54,RUST,-sign_x*.35)
		_box(x,2.66,-1.16,.41,2.04,.43,RUST,sign_x*1.22)
		for i in 2:
			_cyl(x+sign_x*(.69-i*1.53),2.37+.57*i,-1.14,.66,.68,INK,Vector3(PI/2,0,0))
			_cyl(x+sign_x*(.69-i*1.53),2.37+.57*i,-.78,.42,.09,STEEL,Vector3(PI/2,0,0))
		_box(x-sign_x*.84,2.36,-1.12,.21,1.06,.22,WHITE)
		_cyl(x-sign_x*.84,1.78,-1.12,.16,.27,GOLD|GLOW)
	_box(0,.62,.17,12,.64,2.9,INK)
	for i in range(-24,25):
		_cyl(i*.23,.99,.17,.212,2.84,STEEL,Vector3(PI/2,0,0))
	_box(0,.69,1.64,12,.28,.11,RUST)
	var vehicle := SHIP.instantiate() as Node3D
	_set.add_child(vehicle)
	vehicle.scale = Vector3.ONE*.237
	vehicle.position = Vector3(0,1.09,.21)
	_cycle(vehicle,"position:x",-.56,.56,6.7)
	_light(Vector3(0,2.49,.36),0xff8025,3.9,4.2)

func _manufacture(accent: int) -> void:
	for x in [-2.94,2.42]:
		_console(x,-1.94,1.18)
		for i in 5:
			_cyl(x-.52+i*.26,2.38,-2.14,.18,1.12,WHITE)
			_cyl(x-.52+i*.26,2.23,-2.14,.19,.52,accent|GLOW)
	for y in [.12,.34,.78,1.04,3.44,3.63,4.24]:
		_cyl(-.22,y,-.55,3.2 if y<3 else 2.68,.22 if y!=3.44 else .084,STEEL if y!=1.04 and y!=3.44 else accent|GLOW)
	for side in [-1,1]:
		_box(-.22+side*1.28,2.4,-.92,.17,2.87,.24,WHITE)
		_box(-.22+side*1.28,2.4,-.79,.035,1.94,.04,accent|GLOW)
	var crystal := MeshInstance3D.new()
	var gem := PrismMesh.new()
	gem.size = Vector3(1.02,1.63,1.02)
	crystal.mesh = gem
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("74a6a0")
	mat.metallic = .55
	mat.roughness = .18
	crystal.material_override = mat
	_set.add_child(crystal)
	crystal.position = Vector3(-.22,2.21,-.55)
	crystal.rotation.z = .49
	_cycle(crystal,"position:y",2.14,2.36,1.63)
	crystal.create_tween().set_loops().tween_property(crystal,"rotation:y",TAU,9).from(0.0)
	_console(-1.85,1.31,.77)

func _trade() -> void:
	for i in range(-3,4):
		for j in 3:
			if abs(i)<2 and j>0: continue
			var x := i*1.06
			var y := .47+j*.94
			_box(x,y,-2.31,1.01,.88,1.1,0xbf843c if (i+j)%2 else STEEL)
			for side in [-1,1]:
				_box(x+.32*side,y,-2.31,.085,.91,1.12,INK)
			_box(x,y+.09,-1.73,.39,.21,.02,WHITE)
			_box(x-.04,y+.09,-1.706,.19,.088,.02,SLATE)
	_box(0,2.23,-2.57,3.14,2.31,.19,INK)
	_box(0,2.19,-2.44,2.93,2.07,.08,0x192021|GLOW)
	_sign("CARGO   /   05",Vector3(0,2.83,-2.37),.254,GOLD)
	for i in 18:
		var h := .17+i*.043+.28*sin(i*1.76)
		_box(-1.26+i*.145,1.33+h*.5,-2.35,.105,h,.038,(GOLD if i%3==0 else ICE)|GLOW)
	_box(-.26,.5,.5,5.74,.94,1.02,SLATE)
	_box(-.26,.97,.5,5.89,.124,1.17,WHITE)
	_box(-.26,.79,1.02,5.73,.04,.042,GOLD|GLOW)
	_sign("07    /    TRANSIT",Vector3(-.26,.48,1.03),.31)
	for x in [-2,.01,1.57]: _console(x,.44,1.04)

func _training() -> void:
	for i in 4:
		var x := -2.96 + i*1.81
		_box(x,.034,0,.052,.016,7.21,WHITE)
		_box(x,3.57,-.6,.089,.092,6,STEEL)
		var z := -.33 if i%2 else -1.84
		_box(x,2.78,z,.087,1.58,.08,STEEL)
		_box(x,1.57,z,1.2,1.55,.14,WHITE)
		_box(x,2.51,z,.62,.47,.12,WHITE)
		for j in 5:
			_cyl(x,1.62,z+.085+j*.022,1.07-j*.214,.021,0xdb3c38 if j%2==0 else WHITE,Vector3(PI/2,0,0))
		_sign("0%d" % (i+1),Vector3(x,2.51,z+.088),.29,INK)
	for i in range(-2,3):
		_box(i*1.83,.56,1.79,1.49,1.08,.28,INK)
		_box(i*1.83,.99,1.79,1.51,.12,.32,RUST)
		for j in 5:
			_box(i*1.83-.48+j*.22,.54,1.94,.1,.38,.04,STEEL,-.39)
	var scanner := _light(Vector3(0,1.61,.51),0xff3529,2.5,2.31)
	_cycle(scanner,"position:x",-3,2.5,3.1)
