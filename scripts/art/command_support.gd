extends RefCounted

## Local geometry for the command skills. Timings are driven by the simulation.
const CYAN := Color("53edff")
const AMBER := Color("ffab34")

static func _piece(parent: Node3D, mesh: Mesh, at: Vector3, color: Color, lit := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if lit:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		mat.metallic = .29
		mat.roughness = .46
	part.material_override = mat
	parent.add_child(part)
	return part

static func ring(parent: Node3D, radius: float, color: Color, width := .065) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius-width
	mesh.outer_radius = radius+width
	mesh.rings = 64
	mesh.ring_segments = 5
	return _piece(parent,mesh,Vector3.UP*.12,color,true)

static func _box(parent: Node3D, at: Vector3, size: Vector3, ink: Color, lit := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _piece(parent,mesh,at,ink,lit)

static func beams(parent: Node3D, radius: float) -> Node3D:
	var frame := Node3D.new()
	parent.add_child(frame)
	for i in 6:
		var at := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/6.)*radius
		_box(frame,at+Vector3.UP*.5,Vector3(.023,1,.023),CYAN,true)
	return frame

static func impact(parent: Node3D) -> Node3D:
	var shards := Node3D.new()
	parent.add_child(shards)
	for i in 22:
		var splinter := CylinderMesh.new()
		splinter.radial_segments = 4
		splinter.top_radius = 0.
		splinter.bottom_radius = .05+.032*(i%4)
		splinter.height = .36+.18*(i%5)
		var part := _piece(shards,splinter,Vector3.ZERO,AMBER if i%3==0 else Color("cc4931"),true)
		part.rotation = Vector3(1.15,i*2.4,0.)
	return shards

static func cluster(parent: Node3D) -> Node3D:
	var body := Node3D.new()
	parent.add_child(body)
	# Faceted, tapered dark crystal with hot internal fissures. Local zero is the tip.
	for i in 8:
		var pivot := Node3D.new()
		body.add_child(pivot)
		pivot.rotation.y = i*2.4
		pivot.rotation.z = 0. if i==0 else .3+.11*(i%3)
		pivot.position.y = 0. if i==0 else 1.+.27*(i%4)
		var height := 6.6 if i==0 else 2.4+.66*(i%4)
		var radius := 1.14 if i==0 else .51
		for cap in [false,true]:
			var facet := CylinderMesh.new()
			facet.radial_segments = 5
			facet.top_radius = 0. if cap else radius
			facet.bottom_radius = radius if cap else .012
			facet.height = height*(.32 if cap else .68)
			_piece(pivot,facet,Vector3.UP*height*(.84 if cap else .34),Color("55202f") if cap else Color("211527"))
		for j in 5:
			var seam := Node3D.new()
			pivot.add_child(seam)
			seam.rotation.y = j*TAU/5.
			var line := _box(seam,Vector3(0,height*.34,radius*.5),Vector3(.046,height*.704,.046),Color("ff6136") if j%2 else AMBER,true)
			line.rotation.x = atan2(radius,height*.68)
	return body
