shader_type spatial;
render_mode unshaded, cull_disabled;

// Survey coordinates stay fixed when the operator pans or zooms.
varying vec3 terrain;
void vertex() {
	terrain = VERTEX;
}

float isoline(float v) {
	float w = max(fwidth(v), 0.0001);
	return (1.0 - smoothstep(0.0, w, abs(fract(v + 0.5) - 0.5))) * (1.0 - smoothstep(0.18, 0.55, w));
}

void fragment() {
	vec2 p = terrain.xz * vec2(1.0, 0.8);
	float h = terrain.y;
	vec3 n = normalize(cross(dFdx(terrain), dFdy(terrain)));
	if (n.y < 0.0) { n = -n; }
	float sun = max(0.0, dot(n, normalize(vec3(-0.72, 0.56, -0.41))));
	vec3 rock = mix(vec3(0.125, 0.186, 0.211), vec3(0.47, 0.54, 0.54), smoothstep(5.0, 106.0, h));
	vec3 col = rock * (0.47 + 0.77 * sun);
	col += vec3(0.095, 0.115, 0.106) * (isoline(h / 9.0) + 0.7 * isoline(h / 45.0));
	col = mix(vec3(0.036, 0.102, 0.135), col, smoothstep(0.1, 1.7, h));
	col += vec3(0.10, 0.25, 0.27) * (1.0 - smoothstep(0.0, 1.5, abs(h - 1.7)));
	float grid = max(isoline(p.x / 80.0), isoline(p.y / 80.0));
	col += vec3(0.05, 0.072, 0.082) * grid;
	// Two distorted fallout plumes with hazard stripes.
	float d = min(length((p - vec2(765.0, 211.0)) / vec2(156.0, 114.0)),
	              length((p - vec2(319.0, 526.0)) / vec2(104.0, 77.0)));
	d += sin(p.x * 0.057 + p.y * 0.025) * 0.067 + cos(p.y * 0.083) * 0.04 + h * 0.003;
	float edge = max(fwidth(d), 0.003);
	float hatch = isoline((p.x + p.y) / 12.0);
	vec3 rust = vec3(0.96, 0.29, 0.095);
	col = mix(col, rust, (0.13 + 0.19 * hatch) * (1.0 - smoothstep(1.0 - edge, 1.0, d)));
	col = mix(col, rust, 0.89 * (1.0 - smoothstep(0.0, edge * 1.7, abs(d - 1.0))));
	ALBEDO = col;
}
