shader_type spatial;
// Painted, field-repaired enamel. The existing atlas reserves tile 3 for lamps.
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D stains : repeat_enable, filter_linear_mipmap;
uniform sampler2D metal : source_color, repeat_enable, filter_linear_mipmap;
uniform bool hostile = false;
varying vec3 p;
varying vec3 axis;
void vertex() {
	p = VERTEX;
	axis = NORMAL;
}
void fragment() {
	vec3 n = abs(axis);
	vec2 uv = n.y > .65 ? p.xz : (n.x > n.z ? p.zy : p.xy);
	vec3 wear = texture(stains, uv * .36).rgb;
	vec3 sheet = texture(metal, uv * .7).rgb;
	vec3 tint = OUTPUT_IS_SRGB ? pow(COLOR.rgb, vec3(.45455)) : COLOR.rgb;
	vec2 tile = floor(UV * 4.);
	float id = tile.x + 4. * tile.y;
	bool lamp = id == 3.;
	if (hostile && tint.b > tint.r * 1.32 && tint.b > .21) {
		tint = lamp ? vec3(1.,.17,.045) : tint.b * vec3(1.28,.34,.25);
	}
	vec3 base = tint * texture(paint, UV).rgb;
	if (hostile && id == 6.) {
		base = texture(paint, UV - vec2(.25,0.)).rgb * vec3(.87,.26,.21);
	}
	base = mix(base,vec3(dot(base,vec3(.3,.59,.11))),.125);
	float dirt = (1.-smoothstep(.18,1.25,p.y)) * (.45 + .48 * wear.r);
	float chip = smoothstep(.73,.94,wear.r * .64 + sheet.g * .59);
	vec3 runoff = texture(stains, uv * vec2(.91,.115)).rgb;
	float streak = (1.-n.y)*smoothstep(.49,.78,runoff.g)*(1.-smoothstep(.7,2.1,p.y));
	base = mix(base,vec3(.32,.24,.18),.37*streak + .51*chip);
	base *= (.56 + .46*wear.g + .31*sheet.b) * (1.-dirt*.56);
	float rim = pow(1.-max(dot(NORMAL, VIEW),0.),3.);
	ALBEDO = base;
	EMISSION = lamp ? tint * .82 : rim * vec3(.042,.062,.098);
	ROUGHNESS = .55 + dirt*.31;
	METALLIC = .21;
}
void light() {
	float facing = dot(NORMAL, LIGHT);
	float band = .15 + .58*smoothstep(-.05,.06,facing) + .34*smoothstep(.52,.59,facing);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * band / PI;
}
