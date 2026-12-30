shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform vec2 sun = vec2(.43, .46);

void fragment() {
	vec2 p = UV - sun;
	p.x *= 2.;
	vec3 haze = vec3(.91, .92, .925);
	vec3 zenith = vec3(.39, .43, .47);
	float height = clamp(.52 - p.y * 1.75, 0., 1.);
	vec3 sky = mix(haze, zenith, smoothstep(.29, 1.15, height));
	vec2 uv = vec2(p.x, p.y * 3.5);
	float vapour = texture(clouds, uv + TIME * vec2(.0017, 0.)).r;
	vapour += .37 * texture(clouds, uv * 2.9 + TIME * vec2(.003, .0006)).r;
	sky += vec3(.36, .32, .28) * (vapour - .68) * smoothstep(.0, .4, height);
	float d = length(p);
	sky += vec3(.17, .16, .155) * exp(-10. * d) + vec3(.95, .79, .56) * (1. - smoothstep(.036, .037, d));
	for (int i = 0; i < 3; ++i) {
		float f = float(i);
		float ridge = texture(clouds, vec2(p.x * .67, .22 + f * .27)).r * .19;
		ridge += texture(clouds, vec2(p.x * 2.85, .45 + f * .17)).r * .04;
		sky = mix(sky, mix(haze, zenith, .34 + f * .23), smoothstep(.184, .186, p.y + ridge - .045 * f));
	}
	ALBEDO = OUTPUT_IS_SRGB ? sky : pow(max(sky,vec3(.0)), vec3(2.2));
}
