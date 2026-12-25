shader_type spatial;
uniform sampler2D paint : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap;
uniform sampler2D detail : hint_normal,filter_linear_mipmap;
uniform sampler2D scan : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D scan_nr : repeat_enable,filter_linear_mipmap;
uniform sampler2D grime : source_color,repeat_enable,filter_linear_mipmap;
uniform bool vehicle = false;
uniform bool ore = false;
uniform bool deposit = false;
varying vec3 local;
varying vec3 axis;
void vertex(){
	local=VERTEX;
	axis=NORMAL;
}
void fragment(){
	vec3 weights=abs(axis);
	vec2 plane = weights.y>.6 ? local.xz : (weights.x>weights.z ? local.zy:local.xy);
	vec2 coord=plane*(vehicle?.52:.249);
	vec3 detail_pbr=texture(orm,UV).rgb;
	vec3 fine=texture(scan_nr,coord).rgb;
	vec3 worn=texture(scan,coord).rgb;
	vec3 stain=texture(grime,plane*.166+vec2(.32,.18)).rgb;
	vec3 base = texture(paint,UV).rgb;
	vec3 tint = OUTPUT_IS_SRGB ? pow(COLOR.rgb,vec3(.45455)) : COLOR.rgb;
	vec3 colour=base*tint;
	float luma=dot(colour,vec3(.299,.587,.114));
	float damage = smoothstep(.29,.62,.92-stain.g);
	float level=clamp(local.y*.62,0.,1.);
	vec2 tile=floor(UV*4.);
	float id=tile.y*4.+tile.x;
	float crystal=float(tint.r>tint.g*1.65 && tint.g<.47 && tint.r>.32);
	float window=float(abs(id-9.)<.1);
	if(vehicle){
		colour=mix(colour,vec3(luma),.19);
		colour*=.52+worn*1.65;
		colour+=worn*.063;
		colour*=.84+stain*.27;
		colour*=.53+.47*level;
		EMISSION=colour*float(id==3.)*.71;
	}else{
		colour=mix(colour,vec3(luma),.56);
		colour=mix(colour,vec3(.235,.205,.174),damage*.32);
		colour*=.48+worn*.7;
		colour*=.49+stain*.78;
		colour*=.56+.44*level;
		colour*=mix(.76,.63,window);
		float reflections=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
		EMISSION=window*vec3(.071,.086,.1)*(.31+reflections);
		if (ore){
			float veins=smoothstep(.24,.7,worn.r*stain.g+.1);
			float fresnel=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
			vec3 sheen=vec3(.044,.044,.056)*(.22+veins+fresnel*1.2);
			float core=crystal*max(.0,tint.r-.16)*(.38+.87*veins);
			EMISSION=sheen+(deposit?vec3(1.28,.39,.043):vec3(.76,.128,.034))*core;
			colour+=vec3(.091,.082,.079)*veins;
		}
	}
	ALBEDO=colour;
	ROUGHNESS=clamp(mix(detail_pbr.g,fine.b,.42)-.3*window,.28,.99);
	METALLIC=vehicle?.12+.68*detail_pbr.b:.075+detail_pbr.b*.24;
	NORMAL_MAP=vec3(mix(texture(detail,UV).xy,fine.xy,vehicle?.37:.72),1.);
	NORMAL_MAP_DEPTH=vehicle?.52:.91;
}
