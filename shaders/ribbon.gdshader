shader_type spatial;
render_mode unshaded,blend_premul_alpha,depth_draw_never,cull_disabled,fog_disabled,shadows_disabled;
#include "screen.gdshaderinc"
// 雷と光弾の尾。UV.x が道のり、UV.y が幅。k が先頭、tail が尾の長さ
uniform vec3 col; uniform float k=1.0; uniform float tail=9.0; uniform float fade=1.0;
void fragment(){
	float d=abs(UV.y-0.5)*2.0,w=smoothstep(k-tail,k,UV.x)*step(UV.x,k);
	float thin=d/max(w,0.05);
	vec3 c=(vec3(1.0)*exp(-thin*thin*45.0)*2.2+col*exp(-thin*4.0)*max(1.0-thin,0.0)*1.5)*w*fade;
	ALBEDO=enc(c); ALPHA=veil(c);
}
