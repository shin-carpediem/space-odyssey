shader_type spatial;
global uniform float game_time;
#include "noise.gdshaderinc"
#include "fog.gdshaderinc"
uniform vec3 ca; uniform vec3 cb; uniform vec3 cc; uniform float seed; uniform vec3 sun;
varying vec3 p;
void vertex(){ p=normalize(VERTEX); }
void fragment(){
	vec3 q=vec3(p.x,p.y*3.0,p.z);
	float w=fbm(q*3.0+seed+game_time*0.004); float w2=fbm(q*9.0+w*3.0+seed);
	float y=p.y+(w-0.5)*0.09+(w2-0.5)*0.03;
	float s=vnoise(vec3(y*11.0,seed,1.0)); float s2=vnoise(vec3(y*37.0,seed,8.0));
	vec3 col=mix(ca,cb,smoothstep(0.25,0.75,s)); col=mix(col,cc,s2*0.5);
	ALBEDO=col*(0.7+0.5*w2); ROUGHNESS=1.0; SPECULAR=0.0;
	EMISSION=ALBEDO*pow(1.0-max(dot(NORMAL,VIEW),0.0),3.0)*0.05;
	float own=smoothstep(3500.0,7000.0,length(VERTEX))*max(sun_block,atmo_amount); // 地上から見上げる時は、足もとの日や月明かりではなく、この星に当たる本当の日で照らす。陰の側は空に沈む
	EMISSION=mix(EMISSION,vivid(ALBEDO)*pow(max(dot(p,sun),0.0),1.5)*0.9+vec3(0.004,0.006,0.018)*sun_block,own); ALBEDO*=1.0-own;
	FOG=haze_to(length(VERTEX),normalize((INV_VIEW_MATRIX*vec4(-VIEW,0.0)).xyz));
	ALBEDO=enc(ALBEDO); EMISSION=enc(EMISSION)*mix(vec3(1.0),aloft(),own);
}
