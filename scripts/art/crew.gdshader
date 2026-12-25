shader_type spatial;
uniform sampler2D cloth : source_color, filter_linear_mipmap;
uniform sampler2D orm : filter_linear_mipmap;
uniform sampler2D weave : hint_normal, filter_linear_mipmap;
void fragment(){
	vec3 controls=texture(orm,UV).rgb;
	vec3 tint=OUTPUT_IS_SRGB ? pow(COLOR.rgb,vec3(.45455)) : COLOR.rgb;
	ALBEDO=texture(cloth,UV).rgb*mix(tint,vec3(dot(tint,vec3(.3,.59,.11))),.18)*.80;
	ROUGHNESS=clamp(controls.g,.35,.93);
	METALLIC=controls.b*.66;
	NORMAL_MAP=texture(weave,UV).rgb;
	NORMAL_MAP_DEPTH=.21;
	EMISSION=vec3(.08,.088,.11)*pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
}
void light(){
	float ndl=dot(NORMAL,LIGHT);
	float toon=.18+.38*smoothstep(-.04,.035,ndl)+.3*smoothstep(.51,.59,ndl);
	DIFFUSE_LIGHT+=LIGHT_COLOR*toon*ATTENUATION/PI;
	float h=max(0.,dot(NORMAL,normalize(VIEW+LIGHT)));
	SPECULAR_LIGHT+=LIGHT_COLOR*ATTENUATION*pow(h,mix(88.,12.,ROUGHNESS))*(1.-ROUGHNESS)*.16;
}
