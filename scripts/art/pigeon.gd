extends Node3D

## PIGEON-01. The flight and gun clips use disjoint tracks so that a burst
## never restarts a rotor, interrupts hovering, or overrides target tracking.
const RIG := preload("res://assets/city/pigeon_01.glb")
const FINISH := preload("res://scripts/art/pigeon.gdshader")
const CONTACT_TIME := 38.0 / 24.0
const REST_HEIGHT := 2.67 * .39
static var _clips: AnimationLibrary
var flight: AnimationPlayer
var weapon: AnimationPlayer
var frame: MeshInstance3D
var yaw: Node3D
var pitch: Node3D
var muzzle: Node3D
var _material := ShaderMaterial.new()
var _light: OmniLight3D
var _impact: Node3D
var _unit: Node3D
var _dying := false
var _ground := 0.0
var _start := 0.0
var _clock := 0.0
var _hit := false

func setup(unit: Node3D) -> void:
	_unit = unit
	name = "Pigeon01"
	var asset := RIG.instantiate()
	add_child(asset)
	frame = asset.get_node("Root/Airframe")
	yaw = frame.get_node("Yaw")
	pitch = yaw.get_node("Pitch")
	muzzle = pitch.get_node("Breech/Muzzle")
	_material.shader = FINISH
	_material.set_shader_parameter("hostile",unit.faction == &"enemy")
	for part in asset.find_children("*","MeshInstance3D",true,false):
		part.material_override = _material
	_impact = asset.get_node("Root/Impact")
	for effect in [muzzle,frame.get_node("Fault"),_impact]:
		effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flight = asset.get_node("AnimationPlayer")
	if not _clips:
		_clips = AnimationLibrary.new()
		for clip in [&"Idle",&"Attack",&"Death"]:
			var animation := flight.get_animation(clip).duplicate() as Animation
			# glTF import fills missing channels with a one-key rest transform.
			for i in range(animation.get_track_count()-1,-1,-1):
				if animation.track_get_key_count(i)==1:
					animation.remove_track(i)
			if clip == &"Idle": animation.loop_mode = Animation.LOOP_LINEAR
			_clips.add_animation(clip,animation)
	flight.remove_animation_library(&"")
	flight.add_animation_library(&"",_clips)
	weapon = AnimationPlayer.new()
	weapon.name = "Weapon"
	asset.add_child(weapon)
	weapon.add_animation_library(&"",_clips)
	_light = OmniLight3D.new()
	_light.light_color = Color("ffa142")
	_light.omni_range = 1.55
	_light.light_energy = 0
	add_child(_light)
	flight.play(&"Idle")
	flight.seek(fmod(float(unit.get_instance_id()%113)*.073,3.),true)
	unit.defeated.connect(destroy)

func _track(point: Vector3) -> void:
	var direction := frame.to_local(point)-yaw.position
	yaw.rotation.y = atan2(-direction.x,-direction.z)
	var horizontal := Vector2(direction.x,direction.z).length()+pitch.position.z
	pitch.rotation.x = clampf(atan2(direction.y-pitch.position.y+.03,maxf(horizontal,.001)),deg_to_rad(-89.),deg_to_rad(26.))

func fire(point: Vector3) -> Vector3:
	_track(point)
	weapon.play(&"Attack")
	weapon.seek(0.,true)
	_light.position = to_local(muzzle.global_position)
	_light.light_energy = 1.9
	return muzzle.global_position

func _process(delta: float) -> void:
	if _dying:
		_fall(delta)
		return
	if not _unit.is_physics_processing(): return
	_clock += delta
	var speed: float = _unit.velocity.length()
	rotation.x = lerp_angle(rotation.x,-.135*clampf(speed/8.,0.,1.),1.-exp(-7.*delta))
	var target = _unit.target
	if is_instance_valid(target) and target.is_alive() and target.visible_to(_unit.faction):
		_track(target.aim_point(_unit.global_position))
	else:
		yaw.rotation.y = rotate_toward(yaw.rotation.y,.15*sin(_clock*2.09),delta*2.8)
		pitch.rotation.x = rotate_toward(pitch.rotation.x,-.12,delta*2.8)
	_light.position = to_local(muzzle.global_position)
	_light.light_energy = 1.9*muzzle.scale.x if weapon.is_playing() else 0.

func destroy(unit: Node3D) -> void:
	if _dying or not unit.is_visible_in_tree() or not unit.visible_to(&"player"): return
	_dying = true
	_ground = unit.grid_map.elevation(unit.global_position)
	_start = global_position.y
	_unit = null
	weapon.stop()
	muzzle.hide()
	_light.light_energy = 0.
	reparent(unit.get_parent(),true)
	name = "PigeonWreck"
	flight.play(&"Death",.09)
	flight.animation_finished.connect(_finish,CONNECT_ONE_SHOT)

func _fall(delta: float) -> void:
	var t := flight.current_animation_position
	# The source lands on a studio floor. Add only the extra descent from the
	# battlefield altitude, keeping the authored landing bounce and sparks.
	var drop := clampf((t-.36)/(CONTACT_TIME-.36),0.,1.)
	global_position.y = lerpf(_start,_ground+REST_HEIGHT,drop*drop)
	rotation.x = lerp_angle(rotation.x,0.,1.-exp(-10.*delta))
	_material.set_shader_parameter("damage",smoothstep(.1,1.85,t))
	if not _hit and t>=CONTACT_TIME:
		_hit = true
		_light.position = to_local(_impact.global_position)+Vector3.UP*.24
		_light.omni_range = 2.6
		_light.light_energy = 4.
		_light.create_tween().tween_property(_light,"light_energy",0.,.23)

func _finish(_clip: StringName) -> void:
	set_process(false)
	var tween := create_tween()
	tween.tween_property(self,"position:y",position.y-1.34,.46)
	tween.tween_callback(queue_free)
