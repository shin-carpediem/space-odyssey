shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled,fog_disabled,shadows_disabled;
#include "haven.gdshaderinc"
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
// 空間の裂け目。ふちが燃え、中に別の宇宙が見える。wide は開き具合
uniform vec3 col; uniform float wide=0.0; uniform float fade=1.0; uniform float aspect=6.0; uniform float dark=0.0; // dark=1 なら光らない黒い裂け目
void fragment(){
	if(sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard; // 守りの円の中には描かない
	vec2 p=UV*2.0-1.0; float lens=pow(max(1.0-p.x*p.x,0.0),1.4);
	float jag=(vnoise(vec3(p.x*26.0,TIME*2.0,1.0))-0.5)*0.5+(vnoise(vec3(p.x*70.0,TIME*5.0,4.0))-0.5)*0.25;
	float h=lens*(wide*(0.8+jag)+0.012),d=abs(p.y)-h;
	float inside=smoothstep(0.01,-0.01,d);
	vec2 q=vec2(p.x*aspect,p.y);
	float cloud=fbm(vec3(q*1.6,TIME*0.25)),st=pow(vnoise(vec3(q*34.0,2.0)),22.0)*9.0;
	vec3 deep=col*pow(cloud,3.0)*1.8+vec3(0.8,0.9,1.0)*st;
	float rim=exp(-abs(d)*32.0)*lens,halo=exp(-max(d,0.0)*7.0)*lens*(1.0-inside);
	vec3 c=deep*inside+mix(col,vec3(1.0),0.65)*rim*5.0+col*halo*1.6;
	c=mix(c,vec3(0.0),dark);
	ALBEDO=enc(c); ALPHA=clamp(inside+(rim+halo*0.6)*(1.0-0.6*dark),0.0,1.0)*fade;
}
