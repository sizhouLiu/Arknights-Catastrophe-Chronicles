extends Node3D

## Presentation only: IDs match GLB filenames; class stats stay on OperatorTemplate.
const NAMES := ["", "棱堡", "潜潮", "赤隼", "冻原", "闪拍", "蓝调", "金雀", "暮键", "螺帽", "蜂针", "白矢", "铆钉", "锚山", "拳焰", "砾岩", "锯鬃", "雾灯", "风标", "墨羽", "回声"]
const GROUPS := {
	"先锋":[3,5,14], "近卫":[13,7,16,15], "重装":[1,12], "狙击":[19,4,11],
	"术士":[8,20], "医疗":[17,6], "特种":[18,2,10], "后勤":[9]
}
const QUAD := 11
# Front-view landmarks in a 320px orthographic crop (640 px/unit, top Y=.90625).
# Keep helmet visors, covered eyes and narrow painted eyes out of the iris shader.
const IRIS := {
	5: Vector4(149,105,206,92), 6: Vector4(151,110,210,110),
	7: Vector4(113,122,169,109), 8: Vector4(-100,-100,179,120),
	9: Vector4(151,157,209,149), 17: Vector4(140,110,206,107),
	18: Vector4(100,153,158,141), 19: Vector4(-100,-100,216,104),
	20: Vector4(147,92,207,92)
}
const OPTICS := {10: Vector3(164,120,26), 11: Vector3(168,135,30)}
const CROWN := {3:.815, 5:.814, 6:.805, 7:.794, 8:.79, 9:.729, 13:.891, 14:.886,
	15:.87, 16:.86, 17:.813, 18:.75, 19:.82, 20:.847}
var _head: int
var _head_rest: Transform3D
var _face_projection: Transform3D
var number: int
var rig: Skeleton3D
var body: MeshInstance3D
var _rest := {}
var _time := 0.0
var _phase := 0.0
var _stride := 0.0
var combatant: RTSCombatUnit

static func role_of(id: int) -> String:
	for title in GROUPS:
		if id in GROUPS[title]:
			return title
	return ""

static func chosen(title: String, choices: Dictionary) -> int:
	var ids: Array = GROUPS[title.trim_prefix("精英")]
	var candidate = choices.get(title.trim_prefix("精英"),ids[0])
	return int(candidate) if (candidate is int or candidate is float) and int(candidate) in ids else ids[0]

func setup(id: int, height: float, actor: RTSCombatUnit = null) -> void:
	number = id
	combatant = actor
	name = "OP_%02d" % id
	var scene: PackedScene = load("res://assets/operators/%02d.glb" % id)
	var model := scene.instantiate() as Node3D
	add_child(model)
	model.scale = Vector3.ONE * height
	# The quadruped's head points diagonally across the source coordinate frame.
	model.rotation.y = .65 if id == QUAD else 0.0
	rig = model.find_children("*","Skeleton3D",true,false)[0]
	body = model.find_children("*","MeshInstance3D",true,false)[0]
	var mat := body.get_active_material(0) as StandardMaterial3D
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://scripts/art/operator.gdshader")
	finish.set_shader_parameter("base_map",mat.albedo_texture)
	finish.set_shader_parameter("portrait",actor == null)
	finish.set_shader_parameter("exposed_face",id not in [1,2,3,4,10,11,12])
	finish.set_shader_parameter("mechanical",id in [1,2,4,10,11,12])
	finish.set_shader_parameter("hair_line",CROWN.get(id,0.0))
	finish.set_shader_parameter("visor",id in [1,2,3,4,12])
	if not actor:
		finish.set_shader_parameter("iris",IRIS.get(id,Vector4.ZERO))
		finish.set_shader_parameter("optic",OPTICS.get(id,Vector3.ZERO))
		_head = rig.find_bone("Head")
		if _head >= 0:
			_head_rest = rig.get_bone_global_rest(_head)
			_face_projection = Transform3D(Basis(Vector3.UP,model.rotation.y),Vector3.ZERO)
			rig.skeleton_updated.connect(_update_head.bind(finish))
		var ink := ShaderMaterial.new()
		ink.shader = preload("res://scripts/art/operator_ink.gdshader")
		finish.next_pass = ink
	body.material_override = finish
	for i in rig.get_bone_count():
		var ref := rig.get_bone_global_rest(i).basis.orthonormalized()
		var axis := Vector3.RIGHT.rotated(Vector3.UP,-model.rotation.y)
		_rest[rig.get_bone_name(i)] = [i,rig.get_bone_pose_rotation(i),ref.inverse()*axis,ref.inverse()*Vector3.UP]
	_time = id*.37

# Keep portrait highlights on their painted landmarks as the head moves.
func _update_head(material: ShaderMaterial) -> void:
	var to_rest := _head_rest * rig.get_bone_global_pose(_head).affine_inverse()
	material.set_shader_parameter("to_head", _face_projection * to_rest)

# Convert a common character-space pitch axis into each bone's own rest frame.
func _bend(key: StringName, pitch: float, yaw := 0.0) -> void:
	if not _rest.has(key): return
	var bone: Array = _rest[key]
	var q: Quaternion = bone[1] * Quaternion(bone[2],pitch)
	if yaw != 0.0: q *= Quaternion(bone[3],yaw)
	rig.set_bone_pose_rotation(bone[0],q.normalized())

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not rig: return
	var speed := 0.0
	if combatant:
		if not combatant.is_physics_processing(): return
		speed = combatant.velocity.length()
	_time += delta
	_stride = move_toward(_stride,clampf(speed*.28,0,1),delta*7)
	_phase = fmod(_phase+delta*(6+speed*2.35)*_stride,TAU)
	var walk := sin(_phase)*_stride
	var breath := sin(_time*2.28)
	var bob := absf(cos(_phase))*_stride
	var hips: Array = _rest[&"Hips"]
	rig.set_bone_pose_position(hips[0],rig.get_bone_rest(hips[0]).origin + Vector3.UP*(.004*breath+.019*bob))
	_bend(&"Chest",.019*breath+.075*_stride,.043*walk)
	_bend(&"Head",-.012*breath-.05*_stride,.044*sin(_time*.93))
	if number == QUAD:
		_bend(&"Turret",-.03*breath,.092*sin(_time*.87))
		for leg in ["Front.L","Back.R","Front.R","Back.L"]:
			var swing := walk if leg in ["Front.L","Back.R"] else -walk
			_bend("Upper_"+leg,-swing*.28)
			_bend("Lower_"+leg,swing*.19)
			_bend("Foot_"+leg,swing*.09)
		return
	_bend(&"Cape",.18*_stride+.04*breath)
	_bend(&"CapeTip",.08*walk)
	for side in [".L",".R"]:
		var sign_x := 1.0 if side == ".L" else -1.0
		var swing := walk*sign_x
		var knee := maxf(0,cos(_phase)*sign_x)*_stride*.48
		_bend("Thigh"+side,-.41*swing-.45*knee)
		_bend("Shin"+side,knee)
		_bend("Foot"+side,.33*swing-.55*knee)
		if number not in [7,8,15,18,19]:
			_bend("UpperArm"+side,.21*swing+.012*breath)
