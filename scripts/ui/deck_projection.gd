extends Node3D

## World-space emitter: orthogonal wire orbits, moving markers and an expanding
## scan plane. The emitter is a child of the plotter, never a HUD overlay.
var _clock := 0.0
var _orbits: Array[Node3D] = []
var _points: Array[Node3D] = []
var _light := OmniLight3D.new()
var focused := false
var _traces := StandardMaterial3D.new()
var _core := StandardMaterial3D.new()

func _ready() -> void:
	for mat in [_traces,_core]:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_traces.albedo_color = Color(.79,.95,1.,.49)
	_core.albedo_color = Color(.99,.99,1.,.98)
	_light.light_color = Color("e0f1ff")
	_light.omni_range = 1.65
	add_child(_light)
	for i in 4:
		var orbit := Node3D.new()
		add_child(orbit)
		orbit.rotation.z = [-.64,.59,.0,.0][i]
		orbit.rotation.x = [.11,-.14,.014,1.18][i]
		_orbits.append(orbit)
		var radius: float = [.56,.53,.72,.21][i]
		_ring(orbit,radius,.004)
		if i==2: _ring(orbit,.55,.002)
		var pin := _dot(orbit,.014)
		pin.position.x = radius
		_points.append(pin)
	for i in 7:
		var latitude := (i-3)*.33
		_ring(self,.166*cos(latitude),.0027,.166*sin(latitude))
	for i in 5:
		var axis := Node3D.new()
		add_child(axis)
		axis.rotation = Vector3(PI/2,i*PI/5,0)
		_ring(axis,.166,.0027)
	_dot(self,.042)
	var marks := ImmediateMesh.new()
	marks.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in 96:
		var axis := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/96.)
		marks.surface_add_vertex(axis*.62)
		marks.surface_add_vertex(axis*(.711 if i%4==0 else .654))
	for i in 14:
		var point := Vector3.RIGHT.rotated(Vector3.UP, i*TAU/14.)
		marks.surface_add_vertex(point*.08)
		marks.surface_add_vertex(point*.23 + Vector3.DOWN*.49)
	marks.surface_end()
	_mesh(self,marks,_traces)

func _mesh(parent: Node, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = mat
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item

func _ring(parent: Node3D,r: float,thickness: float,y := 0.) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = r-thickness*.5
	ring.outer_radius = r+thickness*.5
	ring.rings = 96
	ring.ring_segments = 4
	_mesh(parent,ring,_traces).position.y = y

func _dot(parent: Node3D,r: float) -> MeshInstance3D:
	var dot := SphereMesh.new()
	dot.radius = r
	dot.height = r*2
	dot.radial_segments = 10
	dot.rings = 6
	return _mesh(parent,dot,_core)

func _process(delta: float) -> void:
	_clock += delta
	rotation.y = .31*_clock
	var pulse := sin(_clock*2.6)
	position.y = 1.74 + .026*pulse
	_light.light_energy = (.54 if focused else .29)+.06*pulse
	_traces.albedo_color.a = .62 if focused else .38+.046*pulse
	for i in _orbits.size():
		_orbits[i].rotation.y = (i+1)*_clock*.46
		_points[i].scale = Vector3.ONE*(1.08+.24*sin(_clock*3+i))
