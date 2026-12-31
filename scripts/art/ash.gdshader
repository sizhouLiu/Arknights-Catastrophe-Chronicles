shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled;
uniform sampler2D turbulence : repeat_enable, filter_linear_mipmap;
uniform bool burning = false;
varying float seed;
void vertex(){
	seed=MODEL_MATRIX[3].x*.212+MODEL_MATRIX[3].z*.018;
	vec3 size=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),1.);
	mat4 facing=mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
	MODELVIEW_MATRIX=VIEW_MATRIX*facing;
	VERTEX.xyz *= size;
}
void fragment(){
	float h=1.-UV.y;
	float drift=sin(TIME*.47+seed+h*5.)*.024;
	vec2 p=vec2(UV.x-h*.29+drift,UV.y);
	vec3 n=texture(turbulence,p*.82+vec2(seed,TIME*.078)).rgb;
	vec3 q=texture(turbulence,p*vec2(.41,.34)+vec2(.1+drift,seed+TIME*.028)).rgb;
	float x=abs(p.x-.34+.19*(n.r-.52));
	float density=1.-smoothstep(.0,.078+h*.384,x);
	density*=smoothstep(0.,.093,h)*(1.-smoothstep(.24,1.,h));
	float soot=clamp((n.g+q.b)*1.55-.56,.025,1.);
	ALBEDO=mix(vec3(.089,.081,.077),vec3(.432,.421,.404),h+.14*n.r);
	ALPHA=density*soot*.77;
	if (burning) {
		float grit=texture(turbulence, UV*vec2(3.5,1.9)+vec2(seed,TIME*.31)).b;
		float seam=length(vec2(x*3.1,(h-.118)*2.45));
		float fire=(1.-smoothstep(.03,.44,seam+.29*(.58-grit)))*smoothstep(0.,.085,h);
		float flare=1.-smoothstep(0.,.71,seam);
		float glow=max(fire,flare*.44);
		ALBEDO=mix(ALBEDO*.64,vec3(1.,.196,.052),glow)+vec3(.75,.46,.07)*pow(fire,3.);
		ALPHA=max(density*(.19+.73*soot),glow*.93);
	}
}
