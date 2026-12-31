extends Node3D

const RIG := preload("res://assets/city/bastion.glb")
const ARMOR := preload("res://scripts/art/bastion.gdshader")
const District := preload("res://scripts/art/district.gd")
const RADIUS := 1.7
const PRINT_HEIGHT := 3.36
const RECOIL := .228 * .68 # Blender's full slide travel at export scale.

var yaw: Node3D
var pitch: Node3D
var slide: Node3D
var muzzle: Node3D
var _rod: Node3D
var _cylinder: Node3D
var _neutral_angle: float
var _rest_z: float
var _armor := ShaderMaterial.new()
var _flash := MeshInstance3D.new()

func _init() -> void:
	var model := RIG.instantiate()
	add_child(model)
	yaw = model.get_node("Base/Yaw")
	pitch = yaw.get_node("Pitch")
	slide = pitch.get_node("Slide")
	muzzle = slide.get_node("Muzzle")
	_rod = pitch.get_node("Rod")
	_cylinder = yaw.get_node("Cylinder")
	_neutral_angle = _ram_angle()
	_rest_z = slide.position.z
	_armor.shader = ARMOR
	for part in model.find_children("*","MeshInstance3D",true,false):
		part.material_override = _armor
	District.contact(self,3.65,3.65,.018)
	_elevate(deg_to_rad(19.))
	var flare := SphereMesh.new()
	flare.radius = .30
	flare.height = .6
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = Color("ffdf86")
	flare.material = light
	_flash.mesh = flare
	_flash.position.z = -.22
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.hide()
	muzzle.add_child(_flash)

func reveal(printed: float) -> void:
	_armor.set_shader_parameter("print_ceiling",global_position.y + PRINT_HEIGHT*printed if printed<1. else 10000.)

# Both ends were baked pointing along the neutral ram, in the yaw frame.
func _ram_angle() -> float:
	var v := pitch.transform * _rod.position - _cylinder.position
	return atan2(v.z,v.y)

func _elevate(angle: float) -> void:
	pitch.rotation.x = angle
	_cylinder.rotation.x = _ram_angle() - _neutral_angle
	_rod.rotation.x = _cylinder.rotation.x - angle

func aim(hit: Vector3, over_partner: bool, step: float) -> void:
	var offset := hit - yaw.global_position
	yaw.rotation.y = rotate_toward(yaw.rotation.y,atan2(-offset.x,-offset.z),step)
	var distance := Vector2(offset.x,offset.z).length() + pitch.position.z
	var elevation := atan2(offset.y - pitch.position.y - slide.position.y,distance)
	var angle := clampf(elevation,deg_to_rad(19. if over_partner else -4.),deg_to_rad(51.))
	_elevate(rotate_toward(pitch.rotation.x,angle,step*.4))

func recoil(elapsed: float) -> void:
	var kick := smoothstep(0.,.045,elapsed) * (1. - smoothstep(.045,.32,elapsed))
	slide.position.z = _rest_z + RECOIL * kick
	_flash.visible = elapsed < .14
	if _flash.visible:
		_flash.scale = Vector3(1.,1.,2.1) * (1.-elapsed/.14)
