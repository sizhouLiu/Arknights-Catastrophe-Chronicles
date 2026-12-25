shader_type spatial;

uniform vec2 grid_size;
uniform bool flat_map = false;
varying float elevation;

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}

float noise_at(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(cell),hash(cell+vec2(1,0)),f.x),
		mix(hash(cell+vec2(0,1)),hash(cell+vec2(1,1)),f.x),f.y);
}

void vertex() {
	elevation = VERTEX.y;
}

void fragment() {
	vec2 grid = UV * grid_size;
	float dust = noise_at(grid*0.48) * 0.42 + noise_at(grid*2.7) * 0.32
		+ noise_at(grid*9.0) * 0.17 + noise_at(grid*22.0) * 0.09;
	float raised = smoothstep(0.12, 1.1, elevation);
	vec3 low = OUTPUT_IS_SRGB ? vec3(0.093,0.162,0.213) : vec3(0.009,0.023,0.037);
	vec3 high = OUTPUT_IS_SRGB ? vec3(0.187,0.298,0.24) : vec3(0.029,0.073,0.046);
	vec3 base = mix(low, high, raised);
	float slope = smoothstep(0.0,0.32,elevation) * (1.0 - smoothstep(0.8,1.25,elevation));
	float rim = 1.0 - smoothstep(0.016, 0.017 + fwidth(elevation), abs(elevation - 0.93));
	float road = flat_map ? 0.0 : smoothstep(0.15,0.85,COLOR.r);
	float tread = smoothstep(0.66,0.91,cos(elevation*25.13274));
	vec3 rock = mix(base, vec3(0.055,0.08,0.101),slope);
	vec3 concrete = OUTPUT_IS_SRGB ? vec3(0.36,0.28,0.14) : vec3(0.11,0.065,0.018);
	ALBEDO = mix(rock*(0.65 + dust),concrete,road);
	EMISSION = rim * (1.0-road) * vec3(0.32,0.47,0.18) + road*tread*vec3(0.65,0.39,0.08);
	ROUGHNESS = 0.94;
}
