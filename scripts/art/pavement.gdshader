shader_type spatial;
uniform sampler2D pavement : filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D dust : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt_nr : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D dust_nr : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D stains : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D scar : hint_default_black, repeat_disable, filter_linear_mipmap_anisotropic;
varying vec2 world;
varying float elevation;
void vertex() {
	world = VERTEX.xz;
	elevation = VERTEX.y;
}
void fragment() {
	vec2 city = UV * vec2(96.,72.);
	vec3 mask = texture(pavement,UV).rgb;
	vec2 t = city*.254;
	vec2 q = city*.407;
	vec3 dark = texture(asphalt,t).rgb;
	vec3 debris = texture(dust,q).rgb;
	vec3 grunge = texture(stains,city*.137).rgb;
	float grit = grunge.g + .45*debris.g;
	float smear = smoothstep(.25,1.,mask.r+grit*.48-.27);
	vec3 street = mix(dark*vec3(.84,.82,.87),debris*vec3(.75,.75,.76),smear);
	street *= (.43+grunge*1.02)*(.14+mask.b*1.17);
	street = mix(street,vec3(.67,.618,.518),mask.g*(.43+grit*.53)*mask.b);
	// Keep the playable basin completely flat. Light and shadow describe the rim.
	street *= vec3(.91,.97,1.08);
	float radius = length(world);
	vec3 scar_map = texture(scar,world/36.+.5).rgb;
	float basin = 1.-smoothstep(5.5,10.,radius+grit*.85);
	float floor_glow = 1.-smoothstep(.2,4.2,radius);
	float lip = scar_map.r*(.64+grit*.57);
	float cut = scar_map.g;
	street = mix(street,vec3(.07,.072,.097)*(.49+grit),basin*.91);
	street = mix(street,vec3(.51,.45,.42)*(.55+grit),lip);
	street *= 1.-.91*cut;
	float pulse = .9+.1*sin(TIME*1.35-radius*.7);
	EMISSION = vec3(1.,.165,.037)*pulse*(scar_map.b*1.62+floor_glow*(.17+.24*cut)+.05*lip);
	float ramp = smoothstep(.05,.85,COLOR.r);
	float slope = smoothstep(.01,.34,elevation)*(1.0-smoothstep(.89,1.24,elevation));
	float edge = 1.0-smoothstep(.028,.042+fwidth(elevation),abs(elevation-.92));
	float seam = smoothstep(.22,.83,cos(elevation*25.13274));
	float stripe = step(.45,fract((city.x+city.y)*4.));
	vec3 iron = vec3(.14,.13,.13);
	vec3 ochre = vec3(.63,.39,.17);
	vec3 wall = mix(iron,ochre,edge*stripe*.6);
	ALBEDO = mix(mix(street*mix(.89,1.,elevation/1.25),wall,slope),mix(iron,ochre,.26+seam*.44),ramp);
	vec3 pbr = mix(texture(asphalt_nr,t).rgb,texture(dust_nr,q).rgb,smear);
	ROUGHNESS = clamp(pbr.b,.55,.97);
	METALLIC = .04+slope*.18;
	NORMAL_MAP = vec3(pbr.xy,1.);
	NORMAL_MAP_DEPTH = .76;
}
