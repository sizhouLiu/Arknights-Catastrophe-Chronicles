class_name KestrelHQ
extends Node3D

## Runtime rig for the supplied KESTREL_07 landship.
## The source asset has separate meshes rather than a skeleton, so deployment
## is animated as a small mechanical assembly with reversible tweens.
const SCENE := preload("res://assets/city/kestrel_07.glb")
const MODEL_SCALE := 0.48

var rig: Node3D
var deployed := false
var moving := false
var _animation: Tween
var _track_phase := 0.0
var _suspension := preload("res://scripts/art/vehicle_grade.gd").new()
var _rest_positions: Dictionary = {}

func _ready() -> void:
	if not rig:
		_build_rig(false)

func setup(expanded: bool) -> void:
	if not rig:
		_build_rig(expanded)
	else:
		set_deployed(expanded, false)

func _build_rig(expanded: bool) -> void:
	rig = SCENE.instantiate()
	rig.name = "Kestrel_07"
	rig.scale = Vector3.ONE * MODEL_SCALE
	add_child(rig)
	for child in rig.get_children():
		if child is Node3D:
			_rest_positions[child.name] = {"position": child.position, "rotation": child.rotation, "scale": child.scale}
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if child is GeometryInstance3D else child.cast_shadow
	_add_contact_shadow()
	set_deployed(expanded, false)

func _add_contact_shadow() -> void:
	var shadow := MeshInstance3D.new()
	shadow.name = "Contact"
	var plane := PlaneMesh.new()
	plane.size = Vector2(8.0, 7.6)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/art/contact.gdshader")
	plane.material = mat
	shadow.mesh = plane
	shadow.position.y = 0.045
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)

func _part(fragment: String) -> Node3D:
	if not rig:
		return null
	for child: Node3D in rig.get_children():
		if fragment in child.name:
			return child
	return null

func _target(child: Node3D, position: Vector3, rotation: Vector3, scale := Vector3.ONE) -> void:
	if not child:
		return
	if _animation:
		_animation.tween_property(child, "position", position, 0.92)
		_animation.tween_property(child, "rotation", rotation, 0.92)
		_animation.tween_property(child, "scale", scale, 0.92)
	else:
		child.position = position
		child.rotation = rotation
		child.scale = scale

func set_deployed(value: bool, animate := true) -> void:
	deployed = value
	if deployed and rig:
		_set_grade(Transform3D.IDENTITY)
	if not rig:
		return
	if _animation and _animation.is_running():
		_animation.kill()
	_animation = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT) if animate else null
	# Folded mode keeps the deck tight against the keel. Expanded mode opens
	# the two side service decks and lifts the stern arm into a base silhouette.
	for child: Node3D in rig.get_children():
		if not _rest_positions.has(child.name):
			continue
		var rest: Dictionary = _rest_positions[child.name]
		var p: Vector3 = rest.position
		var r: Vector3 = rest.rotation
		var s: Vector3 = rest.scale
		var name := child.name.to_lower()
		if "deck hydraulics" in name:
			p.z += (-0.48 if not value and p.z > 0 else 0.48 if value and p.z > 0 else 0.0)
			p.z += (0.48 if not value and p.z < 0 else -0.48 if value and p.z < 0 else 0.0)
			r.x += (-0.18 if not value else 0.0)
		elif "loading deck" in name:
			p.y += -0.48 if not value else 0.0
			r.x += -0.10 if not value else 0.0
		elif "lifting arm" in name:
			p.y += -0.70 if not value else 0.0
			r.x += -0.78 if not value else 0.0
		elif "stern" in name and "cradle" in name:
			p.y += -0.20 if not value else 0.0
		_target(child, p, r, s)
	if _animation:
		_animation.finished.connect(func(): _animation = null)

func _set_grade(road: Transform3D) -> void:
	rig.transform = Transform3D(road.basis.scaled(Vector3.ONE*MODEL_SCALE),road.origin)
	$Contact.transform = road.translated_local(Vector3.UP*.045)

func _process(delta: float) -> void:
	var hq := get_parent() as RTSFacility
	if rig and not deployed and hq and hq.grid_map:
		# Kestrel's nose is -X. Rotate the support frame, not the navigation root.
		var axis := Basis(Vector3.UP,PI*.5)
		var road := _suspension.pose(hq.grid_map,hq.global_position,global_basis*axis,2.48,1.36)
		road.basis = axis*road.basis*axis.inverse()
		_set_grade(road)
	if not rig or deployed: return
	if moving: _track_phase += delta * 12.0
	for child: Node3D in rig.get_children():
		if "crawler" in child.name.to_lower() and _rest_positions.has(child.name):
			var rest: Dictionary = _rest_positions[child.name]
			var origin: Vector3 = rest.position
			var travel := _suspension.wheel_travel(Vector3(-origin.z,0,origin.x)*MODEL_SCALE)
			var bob := sin(_track_phase + float(child.name.hash() % 7))*.025 if moving else 0.0
			child.position.y = origin.y + travel/MODEL_SCALE + bob

