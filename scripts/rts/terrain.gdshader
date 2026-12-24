shader_type spatial;

uniform vec2 grid_size;
varying float elevation;

void vertex() {
	elevation = VERTEX.y;
}

void fragment() {
	vec2 grid = UV * grid_size;
	vec2 dist = abs(fract(grid + 0.5) - 0.5) / max(fwidth(grid), vec2(0.001));
	float line = 1.0 - smoothstep(0.0, 0.85, min(dist.x,dist.y));
	float raised = smoothstep(0.12, 1.1, elevation);
	vec3 low = OUTPUT_IS_SRGB ? vec3(0.093,0.162,0.213) : vec3(0.009,0.023,0.037);
	vec3 high = OUTPUT_IS_SRGB ? vec3(0.215,0.326,0.155) : vec3(0.038,0.087,0.021);
	vec3 base = mix(low, high, raised);
	float slope = smoothstep(0.0,0.32,elevation) * (1.0 - smoothstep(0.8,1.25,elevation));
	float rim = 1.0 - smoothstep(0.016, 0.017 + fwidth(elevation), abs(elevation - 0.93));
	float road = smoothstep(0.15,0.85,COLOR.r);
	float tread = smoothstep(0.66,0.91,cos(elevation*25.13274));
	vec3 rock = mix(base, vec3(0.055,0.08,0.101),slope);
	vec3 concrete = OUTPUT_IS_SRGB ? vec3(0.36,0.28,0.14) : vec3(0.11,0.065,0.018);
	ALBEDO = mix(rock,concrete,road) + line * vec3(0.034,0.07,0.082);
	EMISSION = rim * (1.0-road) * vec3(0.32,0.47,0.18) + road*tread*vec3(0.65,0.39,0.08);
	ROUGHNESS = 0.94;
}
