shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D alloy : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform bool exterior = false;
uniform bool cloth = false;
varying vec3 world;
varying vec3 axis;

void vertex() {
	if (cloth) {
		float fall = 1. - fract((VERTEX.y-.413)/1.017);
		VERTEX.x += .014*fall*sin(1.45*TIME+VERTEX.y*4.+VERTEX.z*18.);
		VERTEX.z += .01*fall*fall*cos(TIME*1.61-3.*VERTEX.y);
	}
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis = abs(MODEL_NORMAL_MATRIX*NORMAL);
}

float pool(vec2 delta, vec2 radius) {
	vec2 q = delta / radius;
	return exp(-dot(q,q));
}

void fragment() {
	vec3 tint = OUTPUT_IS_SRGB ? pow(COLOR.rgb,vec3(.45455)) : COLOR.rgb;
	if (exterior) {
		float fog = smoothstep(11.,58.,-world.z);
		float haze = .13*(1.-smoothstep(.4,1.55,world.y));
		ALBEDO = tint * .09;
		EMISSION = mix(vec3(.585,.609,.64),vec3(.927,.934,.95),fog+.13+haze);
	} else {
		vec2 plane = axis.y>.65 ? world.xz : (axis.x>axis.z ? world.zy : world.xy);
		vec3 grain = texture(alloy, plane*.74).rgb;
		float stain = texture(patina,plane*.29).g;
		vec3 coat = texture(paint,UV).rgb*tint;
		vec2 tile = floor(UV*4.);
		bool luminous = tile.y==0. && tile.x==3.;
		float wear = .802+.256*stain+.137*grain.b;
		float bounce = .68+.32*smoothstep(.0,1.12,world.y);
		float distance_fade = .70+.30*smoothstep(0.,1.6,5.45-world.z);
		float vignette = 1.-.42*smoothstep(.26,.73,length(SCREEN_UV-.5));
		vec3 surface = coat*wear*distance_fade*vignette*vec3(1.,.95,.88);
		vec3 glint = vec3(0.);
		if (world.y < .015) {
			// Window and luminaire reflected on rough sealed floor panels.
			vec3 reflected = reflect(normalize(world-CAMERA_POSITION_WORLD),vec3(0.,1.,0.));
			vec2 hit = world.xy + reflected.xy*(-4.31-world.z)/min(-.01,reflected.z);
			float trail = pool(hit-vec2(-2.06,1.52),vec2(1.27,1.89));
			float strip = pool(hit-vec2(-2.12,3.18),vec2(.43,1.31));
			float chair = pool(world.xz-vec2(-2.34,-3.085),vec2(.493,.427));
			float contact = smoothstep(-3.95,-2.86,world.z)*(1.-chair*.78);
			float skylight = pool(world.xz-vec2(-1.472,.183),vec2(.604,2.03));
			float reflection = (.215*trail+.104*strip+.077*skylight)*(.77+.33*grain.b+.36*stain);
			glint = vec3(.91,.932,1.)*reflection*contact;
			bounce *= (.64+.53*contact)*(.78+.22*smoothstep(-3.54,-2.9,world.x));
		}
		if (world.y>.659 && world.y<.669) {
			float print_shadow = pool(world.xz-vec2(-.39,2.47),vec2(.179,.19));
			print_shadow += pool(world.xz-vec2(-.112,2.27),vec2(.11,.104));
			print_shadow += pool(world.xz-vec2(-.262,2.2),vec2(.079,.077));
			bounce *= 1.-.69*print_shadow;
		}
		ALBEDO = surface*bounce;
		METALLIC = .11;
		ROUGHNESS = .49+.27*grain.b;
		NORMAL_MAP = vec3(grain.xy,1.);
		NORMAL_MAP_DEPTH = .31;
		EMISSION = luminous ? tint*1.19 : surface*vec3(.18,.164,.15)*bounce+glint;
	}
}
