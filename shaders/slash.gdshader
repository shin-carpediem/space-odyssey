shader_type spatial;
render_mode unshaded,blend_premul_alpha,depth_draw_never,cull_disabled,fog_disabled,shadows_disabled;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
// 三日月形の斬光。UV.x が弧に沿う向き、UV.y=0 が刃先。k は 0→1 の一生
uniform vec3 col; uniform float k=0.0; uniform float seed=0.0; uniform float keep=0.0;
void fragment(){
	float u=UV.x,v=UV.y,swept=smoothstep(0.0,0.12,mix(k*3.2,2.0,keep)-u);
	float n=vnoise(vec3(u*5.0-TIME*2.0,v*22.0,seed)),m=fbm(vec3(u*9.0+TIME,v*5.0,seed+5.0));
	float left=1.0-smoothstep(0.35,1.0,k);
	float eaten=smoothstep(k*1.1-0.45,k*1.1-0.15,m+0.25*(1.0-v));   // 消えるときは内側からほどける
	float body=pow(1.0-v,1.8)*(0.18+1.3*n*n)*eaten,edge=exp(-v*16.0)+0.5*exp(-abs(v-0.13)*60.0);
	vec3 c=(col*body*1.7+mix(col,vec3(1.0),0.55)*edge*2.2*eaten)*swept*left*smoothstep(0.0,0.08,u)*smoothstep(1.0,0.92,u);
	ALBEDO=enc(c); ALPHA=veil(c);
}
