shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D brushed : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world;
varying vec3 axis;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	axis = abs(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 uv = axis.y > max(axis.x, axis.z) ? world.xz : (axis.x > axis.z ? world.zy : world.xy);
	float dirt = texture(patina, uv * .36).r;
	vec3 fine = texture(brushed, uv * .73).rgb;
	vec3 tint = OUTPUT_IS_SRGB ? pow(COLOR.rgb, vec3(.45455)) : COLOR.rgb;
	ALBEDO = tint * (.68 + .82 * dirt);
	METALLIC = .28;
	ROUGHNESS = clamp(.31 + fine.b * .43, .32, .87);
	NORMAL_MAP = vec3(fine.xy, 1.);
	NORMAL_MAP_DEPTH = .45;
}
