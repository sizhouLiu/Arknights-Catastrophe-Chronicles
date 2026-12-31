shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float channel = 0.;
uniform bool tabletop = false;
float rule(float x,float half_width){
	float aa=max(.001,fwidth(x)*.64);
	return 1.-smoothstep(half_width,half_width+aa,abs(x));
}
float noise(float k){return fract(sin(k*342.52)*3692.78);}
void fragment(){
	vec2 p=UV-.5;
	p.x*=1.61;
	float t=TIME*.64+channel;
	float grid = max(rule(fract(p.x*12.)-.5,.009),rule(fract(p.y*12.)-.5,.009));
	float ink = grid*.047;
	float signal=0.;
	if(tabletop){
		float r=length(p);
		float angle=atan(p.y,p.x);
		ink+=.63*rule(r-.418,.0017)+.49*rule(r-.384,.002)+.31*rule(r-.154,.002);
		ink+=.57*rule(r-.065,.004);
		ink+=.69*rule(fract(angle*15.27887)-.5,.05)*step(.369,r)*step(r,.407);
		ink+=.29*rule(r-fract(t*.6)*.447,.006);
		ink+=.53*pow(max(0.,cos(angle-t)),36.)*step(r,.396);
		ink+=.27*exp(-9.*r)+.32*rule(p.y,.001)+.21*rule(p.x,.001);
		ink+=.18*rule(abs(p.x)-.694,.003);
		for(int i=0;i<6;i++){
			vec2 pt=vec2(.31*cos(float(i)*2.1),.24*sin(float(i)*3.4));
			signal+=1.-smoothstep(.007,.014,length(p-pt));
		}
	}else{
		vec2 q = p-vec2(.26,0.);
		float radius=length(q);
		if (channel==1. || channel==3. || channel==5.) {
			float level = .17+.5*noise(floor(p.x*22.)+channel)+.06*sin(t*2.+p.x*13.);
			ink+=step(-.14,p.x)*step(fract(p.x*22.),.61)*step(p.y,.35)*step(.35-level,p.y)*.48;
			ink+=.56*rule(abs(p.y)-.38,.004);
		} else {
		ink+=.42*rule(radius-.301,.005)+.46*rule(radius-.253,.001);
		ink+=.36*rule(radius-.16,.003)+.54*rule(radius-.057,.004);
		ink+=.37*pow(max(0.,cos(atan(q.y,q.x)-t*2.)),19.)*step(radius,.282);
		ink+=.52*rule(abs(p.y)-.385,.004)+.49*rule(p.x+.24,.003);
		}
		float row=floor(p.y*18.);
		float width=.07+.34*noise(row+channel+floor(t*1.6));
		float code=step(fract(p.y*18.),.32)*step(abs(p.y),.34)*step(p.x,-.707+width)*step(-.707,p.x);
		ink+=code*(.3+.27*step(.2,fract(p.x*39.)));
		signal+=step(.418,p.y)*step(.21,p.x)*step(.31,fract(p.x*16.))*step(.5,sin(p.x*2.+t*4.));
	}
	vec3 dark=tabletop ? vec3(.125,.151,.167) : vec3(.134,.158,.172);
	vec3 col=dark+vec3(.81,.928,.99)*ink*.84+vec3(.98,.74,.25)*signal;
	ALBEDO=OUTPUT_IS_SRGB?col:pow(col,vec3(2.2));
}
