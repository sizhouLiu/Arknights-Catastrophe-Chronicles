extends Node3D
const LIBRARY := preload("res://assets/city/crew.glb")
const IDS := {"先锋":"Scout","近卫":"Guard","重装":"Shield","狙击":"Rifle","术士":"Arts","医疗":"Medic","特种":"Tech"}
static var _meshes := {}
var _legs: Array[MeshInstance3D] = []
var _phase := 0.0
var _stride := 0.0
var _actor: RTSCombatUnit

func setup(actor: RTSCombatUnit) -> void:
	_actor = actor
	if _meshes.is_empty():
		var suit := ShaderMaterial.new()
		suit.shader = preload("res://scripts/art/crew.gdshader")
		suit.set_shader_parameter("cloth",preload("res://assets/city/paint.png"))
		suit.set_shader_parameter("orm",preload("res://assets/city/orm.png"))
		suit.set_shader_parameter("weave",preload("res://assets/city/normal.png"))
		var source := LIBRARY.instantiate()
		for part: MeshInstance3D in source.get_children():
			part.mesh.surface_set_material(0,suit)
			_meshes[String(part.name)] = part.mesh
		source.free()
	var torso := MeshInstance3D.new()
	torso.mesh = _meshes["Raider" if actor.faction == &"enemy" else IDS.get(actor.profile.title,"Scout")]
	torso.position.y = -0.65
	add_child(torso)
	for side in [-1,1]:
		var leg := MeshInstance3D.new()
		leg.mesh = _meshes.Boot
		leg.position = Vector3(side*.121,.17,side*.04)
		add_child(leg)
		_legs.append(leg)
	rotation.y = 2.88 if actor.faction == &"player" else -2.42

func _process(delta: float) -> void:
	if not _actor.is_physics_processing():
		return
	var speed := _actor.velocity.length()
	if speed > .02 or is_instance_valid(_actor.target) or _actor.order == RTSCombatUnit.Order.GATHER:
		rotation.y = rotate_toward(rotation.y,0.0,delta*10.0)
	_phase += speed*delta*3.8
	_stride = move_toward(_stride,minf(.59,speed*.122),delta*4.0)
	_legs[0].rotation.x = sin(_phase)*_stride
	_legs[1].rotation.x = -_legs[0].rotation.x
	position.y = absf(sin(_phase))*_stride*.104
