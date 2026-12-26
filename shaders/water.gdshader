shader_type spatial;
render_mode cull_disabled;
#include "noise.gdshaderinc"
#include "fog.gdshaderinc"
uniform vec3 col; uniform float lava=0.0;
varying vec3 lp;
void vertex(){ lp=VERTEX; }
void fragment(){
	float d=length(VERTEX); float t=TIME*0.6; float near=smoothstep(900.0,30.0,d);
	vec3 p=lp*0.35;
	vec3 w=vec3(vnoise(p+t),vnoise(p.yzx+t+9.0),vnoise(p.zxy-t+5.0))-0.5;
	w+=vec3(vnoise(lp*0.06+t*0.3),vnoise(lp.yzx*0.06+t*0.3),vnoise(lp.zxy*0.06-t*0.3))-0.5;
	NORMAL=normalize(NORMAL+w*0.16*near);
	float f=pow(1.0-abs(dot(NORMAL,VIEW)),4.0);
	ALBEDO=mix(col,haze_col*0.8+col*0.3,f*0.7*atmo_amount); ROUGHNESS=mix(0.12,0.9,lava); SPECULAR=0.6;
	ALPHA=mix(mix(0.82,1.0,max(f,smoothstep(50.0,900.0,d))),1.0,lava);
	float k=fbm(lp*0.03+t*0.08);
	EMISSION=lava*mix(vec3(0.25,0.02,0.0),vec3(3.5,0.9,0.12),smoothstep(0.42,0.62,k));
	FOG=haze(d);
}
