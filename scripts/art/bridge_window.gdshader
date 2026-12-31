shader_type spatial;
render_mode diffuse_burley;
// Every surface belongs to a physical mesh. UVs only describe local panel wear.
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D alloy : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform bool outside = false;
varying vec3 world;
varying vec3 axis;
void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis = abs(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 tint = OUTPUT_IS_SRGB ? pow(COLOR.rgb,vec3(.45455)) : COLOR.rgb;
	vec2 plane = axis.y>.65 ? world.xz : (axis.x>axis.z ? world.zy : world.xy);
	vec3 brush = texture(alloy, plane*.74).rgb;
	float stain = texture(patina,plane*.29).g;
	vec3 surface = texture(paint,UV).rgb*tint;
	vec2 tile=floor(UV*4.);
	bool luminous = tile.y==0. && tile.x==3.;
	float bounce = smoothstep(-.1,1.25,world.y);
	float floor_light = .39+.61*smoothstep(.7,2.8,abs(world.x+.54)+.43*abs(world.z-1.36));
	float contact = mix(floor_light,1.,smoothstep(.05,.33,world.y));
	float wear = .72+.4*stain+.2*brush.b;
	ALBEDO = surface * wear * (.76+.24*bounce) * contact;
	ROUGHNESS = .48+.29*brush.b;
	METALLIC = .16;
	NORMAL_MAP = vec3(brush.xy,1.);
	NORMAL_MAP_DEPTH = .43;
	EMISSION = luminous ? tint*1.35 : surface*.135;
	if(outside){
		float mist = smoothstep(7.,65.,-world.z);
		ALBEDO = tint*.135;
		EMISSION = mix(vec3(.52,.556,.58),vec3(.918,.949,.977),mist*.88+.11);
	}
}
