shader_type spatial;
render_mode diffuse_burley;

uniform float print_ceiling = 10000.0;
varying float height;

void vertex() {
	height = (MODEL_MATRIX * vec4(VERTEX, 1.)).y;
}

void fragment() {
	if (height > print_ceiling) discard;
	int finish = int(round(UV.x * 32.));
	bool metal = finish == 3 || finish == 4 || finish == 6 || finish == 7 || finish == 8 || finish == 10;
	vec3 paint = OUTPUT_IS_SRGB ? pow(COLOR.rgb, vec3(.45455)) : COLOR.rgb;
	ALBEDO = paint * (metal ? .9 : .69);
	ROUGHNESS = metal ? .4 : .63;
	METALLIC = metal ? .52 : .06;
	float scan = 1. - smoothstep(.01, .10, print_ceiling - height);
	EMISSION = paint * .08 + vec3(.24, .9, 1.) * scan;
}
