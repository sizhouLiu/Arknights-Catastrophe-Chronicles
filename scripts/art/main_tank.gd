extends Node3D

## The model is visual only. The unit owns its orders, health, cooldown and damage.
const RIG := preload("res://assets/city/main_tank.glb")
const ARMOR := preload("res://scripts/art/tank_armor.gdshader")
const BURST := preload("res://scripts/art/tank_burst.gdshader")
const SOOT := preload("res://assets/city/stains.jpg")
var hull: MeshInstance3D
var turret: MeshInstance3D
var cradle: Node3D
var guns: Array[MeshInstance3D]
var muzzles: Array[Node3D]
var armor := ShaderMaterial.new()
var wreck := false
var suspension := preload("res://scripts/art/vehicle_grade.gd").new()
var contact_span := Vector2(1.31,.84)
var _recoil: Tween
var _rng := RandomNumberGenerator.new()

func setup(hostile: bool) -> void:
	name = "MainTank"
	_mount(RIG,hostile)

func _mount(scene: PackedScene, hostile: bool) -> void:
	position.y = -.65
	var source := scene.instantiate()
	hull = source.get_node("Hull")
	source.remove_child(hull)
	source.free()
	add_child(hull)
	turret = hull.get_node("Turret")
	cradle = turret.get_node("Cradle")
	guns = [cradle.get_node("GunL"),cradle.get_node("GunR")]
	muzzles = [guns[0].get_node("MuzzleL"),guns[1].get_node("MuzzleR")]
	armor.shader = ARMOR
	armor.set_shader_parameter("hostile",hostile)
	hull.material_override = armor
	for part in hull.find_children("*","MeshInstance3D",true,false):
		part.material_override = armor

func _physics_process(_delta: float) -> void:
	if wreck: return
	var unit := get_parent() as RTSCombatUnit
	if not unit or not unit.grid_map: return
	var road := suspension.pose(unit.grid_map,unit.global_position,unit.global_basis,contact_span.x,contact_span.y)
	road.origin.y -= unit.terrain_offset
	transform = road

# Traverse in the parent frame around the bearing; pitch only the cradle.
func aim(world_point: Vector3, step: float, _airborne := false) -> bool:
	return _train(turret,cradle,world_point,step,-3.,22.)

func _train(mount: Node3D, pivot: Node3D, point: Vector3, step: float, low: float, high: float) -> bool:
	var offset := mount.get_parent_node_3d().to_local(point) - mount.position
	var horizontal := Vector2(offset.x,offset.z).length()
	var yaw := atan2(-offset.x,-offset.z) if horizontal > .001 else mount.rotation.y
	mount.rotation.y = rotate_toward(mount.rotation.y,yaw,step)
	var elevation := atan2(offset.y-pivot.position.y,maxf(.001,horizontal+pivot.position.z))
	var pitch := clampf(elevation,deg_to_rad(low),deg_to_rad(high))
	pivot.rotation.x = rotate_toward(pivot.rotation.x,pitch,step*.75)
	return absf(angle_difference(mount.rotation.y,yaw)) < .025 and absf(pivot.rotation.x-pitch) < .025

func active_muzzles() -> Array[Node3D]:
	return muzzles

func fire() -> void:
	if wreck or not is_visible_in_tree(): return
	if _recoil: _recoil.kill()
	_recoil = create_tween().set_parallel()
	for i in 2:
		var gun := guns[i]
		var tip := muzzles[i]
		# Keep the hot core on the recoiling barrel; smoke trails the discharge.
		var muzzle := to_local(tip.global_position)
		var forward := global_basis.inverse() * (-tip.global_basis.z)
		_puff(muzzle,forward*.32,.94,.18,false)
		_puff(muzzle+forward*.06,forward*.6+Vector3.UP*.34,.82,.51,true,.115)
		_streak(Vector3.ZERO,Vector3.FORWARD,.95,.096,.135,tip)
		_recoil.tween_property(gun,"position:z",.204,.053).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_recoil.tween_property(gun,"position:z",0.,.32).set_delay(.055).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_light(to_local(muzzles[0].global_position.lerp(muzzles[1].global_position,.5)),3.5,.15)

func _light(at: Vector3, strength: float, duration: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color("ffac52")
	light.omni_range = strength
	light.light_energy = strength*1.5
	light.position = at
	add_child(light)
	var tween := light.create_tween()
	tween.tween_property(light,"light_energy",0.,duration)
	tween.tween_callback(light.queue_free)

func _puff(at: Vector3, drift: Vector3, diameter: float, duration: float, smoke: bool, delay := 0.) -> void:
	var quad := MeshInstance3D.new()
	quad.name = "Smoke" if smoke else "Flash"
	quad.mesh = QuadMesh.new()
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.extra_cull_margin = diameter
	var material := ShaderMaterial.new()
	material.shader = BURST
	material.set_shader_parameter("soot",SOOT)
	material.set_shader_parameter("smoke",smoke)
	material.set_shader_parameter("seed",_rng.randf())
	quad.material_override = material
	quad.position = at
	quad.scale = Vector3.ONE*.001
	add_child(quad,true)
	var tween := quad.create_tween().set_parallel()
	tween.tween_property(quad,"scale",Vector3.ONE*diameter,duration*.74).set_delay(delay).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(quad,"position",at+drift,duration).set_delay(delay)
	tween.tween_method(func(t: float): material.set_shader_parameter("phase",t),0.,1.,duration).set_delay(delay)
	tween.chain().tween_callback(quad.queue_free)

func _streak(at: Vector3, direction: Vector3, length: float, radius: float, duration: float, mount: Node3D = null) -> void:
	var jet := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = .001
	cone.bottom_radius = radius
	cone.height = length
	cone.radial_segments = 6
	jet.mesh = cone
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("fff7bc")
	jet.material_override = mat
	jet.quaternion = Quaternion(Vector3.UP,direction.normalized())
	jet.position = at+direction*length*.5
	var parent: Node3D = mount if mount else self
	parent.add_child(jet)
	var tween := jet.create_tween().set_parallel()
	var end := at if mount else jet.position+direction*length*.76
	tween.tween_property(jet,"position",end,duration)
	tween.tween_property(jet,"scale",Vector3.ONE*.01,duration)
	tween.chain().tween_callback(jet.queue_free)

func destroy(unit: Node3D) -> void:
	# Keep the visual rig alive only. The defeated combat entity is freed this frame.
	if wreck or not unit.is_visible_in_tree() or not unit.visible_to(&"player"): return
	wreck = true
	if _recoil: _recoil.kill()
	reparent(unit.get_parent(),true)
	name = "TankWreck"
	var center := turret.position+Vector3.UP*.32
	_light(center,4.7,.38)
	_puff(center,Vector3.UP*.86,3.7,.65,false)
	for i in 6:
		var ray := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/6.0)
		var p := center+ray*.74+Vector3.UP*_rng.randf_range(-.06,.21)
		_puff(p,ray*.52+Vector3.UP*.54,1.87,.52,false,.039*i)
		_puff(p,Vector3(.66,1.9,0)+ray*.64,2.61,1.62,true,.13*i)
	for i in 14:
		var dir := Vector3(1,_rng.randf_range(.12,1.17),0).normalized().rotated(Vector3.UP,TAU*i/14.)
		_streak(center+dir*.45,dir,_rng.randf_range(.5,1.7),.036,.29)
	var tween := create_tween().set_parallel()
	tween.tween_method(func(t: float): armor.set_shader_parameter("charred",t),0.,1.,.41)
	tween.tween_property(turret,"position",turret.position+Vector3(.24,1.14,.24),.27).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(turret,"position",Vector3(.45,.63,.56),.42).set_delay(.27).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_property(turret,"rotation:z",.42,.69)
	tween.tween_property(turret,"rotation:y",turret.rotation.y+.91,.72)
	tween.tween_property(hull,"position:y",-.14,.48)
	tween.tween_property(self,"scale",Vector3.ONE*.001,.47).set_delay(2.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)
