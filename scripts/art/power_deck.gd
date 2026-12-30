extends Node3D

const HALL := preload("res://assets/city/power_deck.glb")
const PAINT := preload("res://scripts/art/bridge_window.gdshader")
const DISPLAY := preload("res://scripts/art/telemetry.gdshader")
# Keep the whole hall inside the ship stage's directional shadow range.
const UNIT := .44
const TARGET := Vector3(0, 5.12, 0)
const ARM := Vector3(8.6, 5.16, 28.5)
const STATIONS := {
	"generator": Vector3(.32, 6.56, .65),
	"storage": Vector3(-10.41, 6.69, 1.67),
	"reactor": Vector3(7.88, 7.1, .65),
	"cooling": Vector3(-7.23, 1.78, 3.04),
	"backup": Vector3(-1.39, 1.13, 2.09),
	"control": Vector3(-3.34, 9.69, -2.52),
	"distribution": Vector3(9.1, 9.19, -3.47),
	"access": Vector3(7.11, 1.04, 1.37),
}

var lens: Camera3D
var anchors: Dictionary = {}
var _rotor: Node3D
var _fan: Node3D
var _plasma: OmniLight3D
var _flare: Sprite3D
var _time := 0.
var _dragging := false
var _zoom := 1.
var _distance := 1.
var _offset := Vector2.ZERO
var _pan := Vector2.ZERO

func build(camera: Camera3D) -> void:
	lens = camera
	var metal := ShaderMaterial.new()
	metal.shader = PAINT
	metal.set_shader_parameter("paint", preload("res://assets/city/paint.png"))
	metal.set_shader_parameter("alloy", preload("res://assets/city/alloy_nr.jpg"))
	metal.set_shader_parameter("patina", preload("res://assets/city/stains.jpg"))
	var model := HALL.instantiate() as Node3D
	add_child(model)
	model.scale = Vector3.ONE * UNIT
	for part: MeshInstance3D in model.get_children():
		part.material_override = metal
	_rotor = model.get_node("Coupling")
	_rotor.position = Vector3(2.104, 5.68, .46)
	_fan = model.get_node("Exhaust")
	_fan.position = Vector3(8.14, 7.35, .443)
	for station: String in STATIONS:
		anchors[station] = model.to_global(STATIONS[station])
	for i in range(6):
		var x := -9.33 + i * 1.012
		_screen(model, Vector3(x, 10.21, -2.572), Vector2(.874, .583), i)
		_screen(model, Vector3(x, 10.925, -2.692), Vector2(.787, .497), i + 2)
	_light(Vector3(-6, 11.44, -.42), Color("9bbce1"), .94, 6.6)
	_light(Vector3(-1.13, 7.57, 2.71), Color("fff7ee"), .86, 5.9)
	_light(Vector3(4.32, 7.91, 1.91), Color("fff5e9"), 1.43, 5.2)
	_light(Vector3(3.44, 7.23, -2.32), Color("fff7ed"), 1.79, 5.2)
	_light(Vector3(-.82, 3.32, 2.28), Color("d1d8de"), 1.28, 6.)
	_light(Vector3(-7.17, 1.81, 3.34), Color("68bdff"), .84, 1.65)
	_light(Vector3(8.31, 5.89, 1.55), Color("ff8d46"), .72, 1.79)
	_plasma = _light(Vector3(1.32, 5.62, .83), Color("ff7824"), 2.6, 2.17)
	_flare = _glow(model, Vector3(1.28, 5.68, .956), Color("ff7722"), 2.35)
	_glow(model, Vector3(-7.225, 1.776, 3.068), Color("68bdff"), 1.14)
	_update_camera()

func _screen(parent: Node3D, at: Vector3, size: Vector2, channel: int) -> void:
	var mesh := QuadMesh.new()
	mesh.size = size
	var material := ShaderMaterial.new()
	material.shader = DISPLAY
	material.set_shader_parameter("channel", float(channel))
	var panel := MeshInstance3D.new()
	panel.position = at
	panel.mesh = mesh
	panel.material_override = material
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(panel)

func _light(at: Vector3, tint: Color, energy: float, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at * UNIT
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.omni_range = reach * UNIT
	lamp.omni_attenuation = 1.15
	add_child(lamp)
	return lamp

# Local optical bloom only; leave the stage environment and HUD untouched.
func _glow(parent: Node3D, at: Vector3, tint: Color, width: float) -> Sprite3D:
	var profile := GradientTexture2D.new()
	profile.fill = GradientTexture2D.FILL_RADIAL
	profile.fill_from = Vector2(.5, .5)
	profile.fill_to = Vector2(1., .5)
	profile.gradient = Gradient.new()
	profile.gradient.offsets = PackedFloat32Array([0., .17, .4, 1.])
	profile.gradient.colors = PackedColorArray([Color(tint, .68), Color(tint, .39), Color(tint, .15), Color(tint, 0.)])
	var glow := Sprite3D.new()
	glow.position = at
	glow.texture = profile
	glow.pixel_size = width / profile.width
	glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(glow)
	return glow

func inspect(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = event.pressed
		elif event.pressed:
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP: _zoom = maxf(.54, _zoom - .065)
				MOUSE_BUTTON_WHEEL_DOWN: _zoom = minf(1.06, _zoom + .065)
				MOUSE_BUTTON_MIDDLE: reset_view()
	elif event is InputEventMouseMotion and _dragging and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		var scale_per_pixel := 15.36 * _distance / maxf(1., get_viewport().get_visible_rect().size.y)
		var limit := Vector2(1.48, .73) + Vector2(11., 6.) * maxf(0., 1. - _zoom)
		_offset = (_offset + Vector2(-event.relative.x, event.relative.y) * scale_per_pixel).clamp(-limit, limit)

func reset_view() -> void:
	_zoom = 1.
	_offset = Vector2.ZERO
	_dragging = false

func _update_camera() -> void:
	var target := TARGET + Vector3(_pan.x, _pan.y, 0)
	var parallax := Vector3(.134 * sin(_time * .29), .049 * sin(_time * .47), 0.)
	var eye := target + ARM * _distance + parallax
	lens.look_at_from_position(to_global(eye * UNIT), to_global(target * UNIT), Vector3.UP)
	var view := get_viewport().get_visible_rect().size
	var fit := maxf(1., 16. * view.y / (9. * maxf(1., view.x)))
	lens.fov = rad_to_deg(2. * atan(.259 * fit))

func _process(delta: float) -> void:
	if not lens or not is_visible_in_tree(): return
	_time += delta
	_rotor.rotation.x = fmod(_time * 1.58, TAU)
	_fan.rotation.y = fmod(_time * -2.83, TAU)
	var pulse := .12 * sin(_time * 3.6) + .035 * sin(_time * 9.)
	_plasma.light_energy = 2.62 + pulse * 2.
	_flare.modulate.a = .83 + pulse
	var weight := 1. - exp(-8. * delta)
	_pan = _pan.lerp(_offset, weight)
	_distance = lerpf(_distance, _zoom, weight)
	_update_camera()
