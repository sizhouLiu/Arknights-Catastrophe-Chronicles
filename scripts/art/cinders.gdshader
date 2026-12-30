shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
// One stationary MultiMesh; each flake wraps through its own wind column.
varying float phase;
varying float seed;
void vertex() {
	seed = fract(float(INSTANCE_ID)*.618034);
	phase = fract(seed+TIME*(.044+.039*seed));
	vec3 at = MODEL_MATRIX[3].xyz;
	at.y += (1.-phase)*12.;
	at.x += phase*7. + .6*sin(TIME*1.4+seed*70.);
	at.z += sin(phase*12.+seed*37.);
	mat4 face = mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],vec4(at,1.));
	MODELVIEW_MATRIX = VIEW_MATRIX * face;
	VERTEX.xy *= vec2(.045+.095*seed,.024+.057*abs(cos(TIME*2.+seed*500.)));
}
void fragment() {
	float mask = 1.-smoothstep(.16,.5,length(UV-.5));
	ALBEDO = seed>.91 ? vec3(1.,.42,.12) : mix(vec3(.16,.15,.16),vec3(.88,.85,.81),seed);
	ALPHA = mask*smoothstep(.0,.15,phase)*(1.-smoothstep(.81,1.,phase))*.78;
}
