extends "res://scripts/art/main_tank.gd"

## Scout_Rig: the roof mount traverses relative to the main turret, never the hull.
const SCOUT := preload("res://assets/city/scout_8x8.glb")
var remote: Node3D
var pivot: Node3D
var cannon: Node3D
var aa_muzzles: Array[Node3D]
var wheels: Array[Node3D] = []
var _air := false
var _previous := Vector3.ZERO
var _tracked := false
var _axles: Array[Vector3] = []
var _home_z: Dictionary = {}

func setup(hostile: bool) -> void:
	name = "Scout8x8"
	contact_span = Vector2(.94,.54)
	_mount(SCOUT,hostile)
	remote = turret.get_node("Remote")
	pivot = remote.get_node("Pivot")
	cannon = pivot.get_node("Cannon")
	aa_muzzles = [cannon.get_node("MuzzleAA")]
	for part in [guns[0],guns[1],cannon]:
		_home_z[part] = part.position.z
	for child in hull.get_children():
		if child.name.begins_with("Wheel"):
			wheels.append(child)
			_axles.append(child.position)

func _physics_process(_delta: float) -> void:
	if wreck: return
	super._physics_process(_delta)
	var here := global_position
	var distance := (here-_previous).dot(-global_basis.z) if _tracked else 0.0
	for i in wheels.size():
		var axle := _axles[i]
		wheels[i].position.y = axle.y + suspension.wheel_travel(axle)
		if absf(distance) > .00001:
			wheels[i].rotate_x(-distance/axle.y)
	_tracked = true
	_previous = here

func aim(world_point: Vector3, step: float, airborne := false) -> bool:
	_air = airborne
	if _air:
		return _train(remote,pivot,world_point,step*1.5,-5.,89.)
	remote.rotation.y = rotate_toward(remote.rotation.y,0.,step)
	pivot.rotation.x = rotate_toward(pivot.rotation.x,0.,step)
	return _train(turret,cradle,world_point,step,-5.,25.)

func active_muzzles() -> Array[Node3D]:
	return aa_muzzles if _air else muzzles

func fire() -> void:
	if wreck or not is_visible_in_tree(): return
	if _recoil: _recoil.kill()
	_recoil = create_tween().set_parallel()
	var tips := active_muzzles()
	var size := .36 if _air else .52
	for tip in tips:
		var gun := tip.get_parent_node_3d()
		var rest: float = _home_z[gun]
		var muzzle := to_local(tip.global_position)
		var forward := global_basis.inverse() * (-tip.global_basis.z)
		_puff(muzzle,forward*.19,size,.122,false)
		_puff(muzzle+forward*.08,forward*.31+Vector3.UP*.27,size,.35,true,.085)
		_streak(Vector3.ZERO,Vector3.FORWARD,size,.049,.096,tip)
		var travel := .02624 if _air else .06208
		_recoil.tween_property(gun,"position:z",rest+travel,.036).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_recoil.tween_property(gun,"position:z",rest,.14 if _air else .23).set_delay(.037).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_light(to_local(tips[0].global_position.lerp(tips[-1].global_position,.5)),size*4.7,.10)
