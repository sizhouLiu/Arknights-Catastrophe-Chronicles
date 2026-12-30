shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D soot : repeat_enable, filter_linear_mipmap;
uniform float phase = 0.;
uniform bool smoke = false;
uniform float seed = 0.;
void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(0.,0.,0.,1.)).xyz;
	VERTEX = VERTEX * vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),1.);
	MODELVIEW_MATRIX = mat4(vec4(1.,0.,0.,0.),vec4(0.,1.,0.,0.),vec4(0.,0.,1.,0.),vec4(center,1.));
}
void fragment(){
	vec2 p = UV-.5;
	float scale = mix(1.28,.74,phase);
	vec2 flow = p*scale+vec2(seed,phase*.18);
	float cloud = texture(soot,flow).r*.63 + texture(soot,flow*2.7+seed).g*.37;
	float r = 2.*length(p)+(.49-cloud)*.59;
	float a = (1.-smoothstep(.46,.94,r))*(1.-smoothstep(.28,1.,phase));
	if(smoke){
		ALBEDO = mix(vec3(.062,.057,.063),vec3(.51,.48,.44),cloud*.8+phase*.22);
		ALPHA = a*.84;
	}else{
		float falloff = r+.56*phase;
		ALBEDO = mix(vec3(1.,.97,.67),vec3(1.,.47,.063),smoothstep(.18,.65,falloff));
		ALBEDO = mix(ALBEDO,vec3(.67,.1,.019),smoothstep(.64,1.05,falloff));
		ALPHA = a;
	}
}
