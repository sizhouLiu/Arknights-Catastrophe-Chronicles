shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// A fine secondary silhouette only at portrait scale, about one pixel at 720p.
void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.);
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
	clip.xy += n.xy * vec2(2.0)/VIEWPORT_SIZE * clip.w * clamp(VIEWPORT_SIZE.y/720.,1.,2.) * 1.22;
	POSITION = clip;
}
void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? vec3(.087,.071,.139) : vec3(.005,.003,.013);
}
