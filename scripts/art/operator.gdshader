shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

// The rigs only carry a painted albedo. Grade in display space on both renderers.
uniform sampler2D base_map : source_color, filter_linear_mipmap_anisotropic;
uniform bool portrait = true;
uniform bool exposed_face = true;
uniform bool mechanical = false;
uniform bool visor = false;
uniform vec3 key_dir = vec3(-.64,.52,.56);
uniform float hair_line = 0.;
uniform mat4 to_head;
uniform vec4 iris;
uniform vec3 optic;
varying vec3 local;

void vertex() {
	local = VERTEX;
	if (portrait) {
		vec3 head = (to_head * vec4(VERTEX,1.)).xyz;
		local = mix(VERTEX,head,smoothstep(.47,.58,VERTEX.y));
	}
}

float disc(vec2 p, float r) {
	return 1.-smoothstep(r-.055,r+.055,length(p));
}

vec3 glass(vec3 color, vec2 uv, float lens) {
	float d = length(uv);
	float shine = disc(uv+vec2(.34,.38),.188) + .73*disc(uv-vec2(.38,.23),.084);
	float bottom = smoothstep(.10,.72,uv.y)*(1.-smoothstep(.59,.96,d));
	float pupil = disc(uv*vec2(1.38,.95),.39);
	vec3 polished = color*(.79+.27*uv.y)*(1.-.4*pupil);
	polished += bottom*(color*.53+vec3(.11,.13,.17));
	polished = mix(polished,vec3(1.,.992,.98),.91*shine);
	return mix(color,polished,lens*(1.-smoothstep(.76,1.04,d)));
}

void fragment() {
	vec3 texel = texture(base_map,UV).rgb;
	if (portrait) {
		vec3 blur = textureLod(base_map,UV,1.5).rgb;
		texel += clamp((texel-blur)*.65,vec3(-.052),vec3(.052));
	}
	vec3 c = OUTPUT_IS_SRGB ? texel : pow(max(texel,vec3(0.)),vec3(1./2.2));
	float l = dot(c,vec3(.26,.62,.12));
	float sat = max(max(c.r,c.g),c.b)-min(min(c.r,c.g),c.b);
	vec3 n = normalize(NORMAL);
	float nv = clamp(dot(n,VIEW),0.,1.);
	vec3 key = normalize(key_dir);
	float ndl = dot(n,key);
	float half_dot = clamp(dot(n,normalize(VIEW+key)),0.,1.);
	float high = smoothstep(.535,.62,local.y);
	float front = high*smoothstep(.025,.107,local.z)*(1.-smoothstep(.10,.175,abs(local.x)));
	float skin = exposed_face ? smoothstep(.48,.73,c.r)*smoothstep(.016,.099,c.r-c.b)*(1.-smoothstep(.23,.41,sat))*mix(.69,front,high) : 0.;
	float crown = hair_line > 0. ? smoothstep(hair_line-.135,hair_line-.039,local.y) : 0.;
	float hair = crown*(1.-skin)*(1.-front*smoothstep(.66,.93,l)*(visor?1.:0.));
	float neutral = 1.-smoothstep(.055,.185,sat);
	float plate = (mechanical ? .94 : .12+.72*neutral*smoothstep(.31,.77,l))*(1.-skin)*(1.-hair);
	float fabric = (1.-high)*(1.-skin)*(1.-plate);

	// Broad fabric light, sharper planes on plates, softened cheeks under the fringe.
	float band = .38*smoothstep(-.47,.84,ndl)+.42*smoothstep(.02,.118,ndl)+.2*smoothstep(.56,.71,ndl);
	vec3 base = clamp(mix(vec3(l),c,1.25)*1.12-.062,vec3(.024),vec3(1.));
	vec3 lit = base*mix(vec3(.48,.535,.73),vec3(1.1,1.058,1.03),band);
	float soft = smoothstep(-.69,.55,ndl);
	float temple = smoothstep(.055,.142,local.x);
	vec3 complexion = c*mix(vec3(.94,.73,.81),vec3(1.045,1.006,1.),.43+.56*soft-.27*temple);
	complexion *= 1.-high*smoothstep(.692,.78,local.y)*vec3(.028,.115,.109);
	lit = mix(lit,complexion,skin);
	float arc = local.y-hair_line+.038*abs(n.x)+.008*n.z;
	float strands = .66+.34*smoothstep(.12,.48,abs(n.x));
	float lock = (1.-smoothstep(.003,.019,abs(arc)))*strands;
	float sheen = lock*smoothstep(.09,.65,ndl)+.39*smoothstep(.84,.981,half_dot);
	lit += vec3(.90,.90,1.)*hair*sheen*.235*(1.-.49*l);
	lit += vec3(.57,.74,.98)*fabric*.1*pow(1.-nv,2.);
	vec3 reflected = reflect(-VIEW,n);
	float strip = 1.-smoothstep(.026,.11,abs(reflected.y+.26*reflected.x-.38));
	lit += plate*(vec3(.81,.87,1.)*(.105*smoothstep(.91,.97,half_dot)+.12*pow(half_dot,72.)) + vec3(.064,.094,.127)*strip);
	if (portrait) {
		// Project an eye pair only on the front of a calibrated head, not the rear hair.
		vec2 px = vec2(160.+local.x*640.,580.-local.y*640.);
		if (iris.x!=0. && local.z>.04) {
			vec2 a=px-iris.xy;
			vec2 b=px-iris.zw;
			vec2 nearest=dot(a,a)<dot(b,b)?a:b;
			lit = glass(lit,nearest/vec2(10.,12.),smoothstep(.04,.08,local.z));
		}
		if (optic.z>0. && local.z>.04) {
			vec2 glass_uv = (px-optic.xy)/optic.z;
			float d = length(glass_uv);
			vec3 glow = optic.z>28. ? vec3(1.,.133,.06) : vec3(1.,.64,.08);
			lit += glow*(.68*exp(-5.*d*d)+.32*(1.-smoothstep(.028,.085,abs(d-.81))));
			lit += vec3(.75,.85,1.)*disc(glass_uv+vec2(.33,.37),.125);
		}
	}
	float rim = (1.-smoothstep(.025,.325,nv))*(1.-skin);
	float side = smoothstep(.12,.92,n.x+.34*n.y);
	vec3 edge = mix(vec3(.11,.26,.45),vec3(1.,.81,.61),side);
	lit += rim*edge*(.36+.44*side)*(.91-.46*l);
	lit *= .83+.17*smoothstep(.04,.53,local.y);
	lit = clamp(lit,vec3(.0),vec3(.995));
	vec3 grade = OUTPUT_IS_SRGB ? lit : pow(lit,vec3(2.2));
	ALBEDO = portrait ? vec3(0.) : grade*.73;
	EMISSION = grade*(portrait ? 1.0 : .67);
}

void light() {
	if (!portrait && LIGHT_IS_DIRECTIONAL) {
		float ndl = dot(NORMAL,LIGHT);
		DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*(.20+.48*smoothstep(-.07,.17,ndl))/PI;
	}
}
