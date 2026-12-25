shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,shadows_disabled;
uniform float strength = .53;
void fragment() {
	vec2 p = abs(UV*2.-1.);
	float distance_to_center = pow(pow(p.x,3.6)+pow(p.y,3.6),1./3.6);
	ALBEDO = vec3(.023,.018,.014);
	ALPHA = strength*(1.-smoothstep(.25,1.,distance_to_center));
}
