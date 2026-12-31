shader_type spatial;
render_mode diffuse_burley;
uniform bool hostile = false;
uniform float charred : hint_range(0.,1.) = 0.;
void fragment() {
	// Material numbers from the rig, not texture UVs. One draw per moving part.
	int finish = int(round(UV.x*32.));
	vec3 paint = OUTPUT_IS_SRGB ? pow(COLOR.rgb,vec3(.45455)) : COLOR.rgb;
	if (hostile && finish == 9) paint = vec3(.94,.094,.046);
	if (hostile && finish == 1) paint *= vec3(1.,.57,.52);
	bool metal = finish==4 || finish==5 || finish==6 || finish==10 || finish==12;
	bool lamp = finish==14 || finish==15 || finish==16 || finish==18 || finish==19 || finish==20;
	ALBEDO = mix(paint*.83,paint*.136+vec3(.045,.042,.039),charred);
	ROUGHNESS = mix(metal ? .37 : .65,.98,charred);
	METALLIC = metal ? .57 : .09;
	EMISSION = (lamp ? paint*1.28 : paint*.08)*(1.-charred);
	if (finish == 9 || lamp) EMISSION += vec3(.64,.075,.009)*charred;
}
