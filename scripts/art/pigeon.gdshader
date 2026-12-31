shader_type spatial;
render_mode diffuse_burley;
uniform bool hostile = false;
uniform float damage : hint_range(0.,1.) = 0.;
void fragment() {
	int surface = int(round(UV.x * 32.));
	vec3 paint = OUTPUT_IS_SRGB ? pow(COLOR.rgb,vec3(.45455)) : COLOR.rgb;
	bool lamp = surface==24 || surface==25 || surface==14;
	bool spark = surface>=26 && surface<=28;
	bool steel = surface==4 || surface==5 || surface==12 || surface==20 || surface==31;
	if (hostile && surface==1) paint *= vec3(1.,.57,.51);
	if (hostile && (surface==9 || lamp)) paint = vec3(1.,.10,.048);
	ALBEDO = paint*mix(.83,.39,damage);
	METALLIC = steel ? .52 : .1;
	ROUGHNESS = mix(steel ? .36 : .63,.92,damage);
	EMISSION = paint * (spark ? 1.85 : (lamp ? 1.05*(1.-damage) : .105));
}
