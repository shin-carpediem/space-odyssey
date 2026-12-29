shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_disabled,fog_disabled,shadows_disabled;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
// 番人の大技の前ぶれ。床を走る裂け目が、奥から照らされながら伸びる。UV=(道のり0〜1, 幅-1〜1) UV2=(伸びはじめる時, 長さm) COLOR.r=1 なら天井から垂れる細い光
uniform vec3 col; uniform float grow=0.0; uniform float heat=0.0;
void fragment(){
	float x=UV.x*UV2.y, s=UV2.x*37.0; float at=UV2.x+UV.x*(1.0-UV2.x); float on=smoothstep(at,at+0.06,grow*1.08);
	float jag=(vnoise(vec3(x*0.7,s,1.0))-0.5)*0.9+(vnoise(vec3(x*2.6,s,4.0))-0.5)*0.45+(vnoise(vec3(x*9.0,s,8.0))-0.5)*0.16; if(COLOR.r>0.5) jag=0.0;
	float ends=smoothstep(0.0,0.06,UV.x)*smoothstep(1.0,0.82,UV.x); if(COLOR.r>0.5) ends=1.0;
	float d=abs(UV.y-jag*ends*0.8); float w=(0.03+0.10*heat*vnoise(vec3(x*1.7,s,2.0)))*(0.25+0.75*ends);
	float line=smoothstep(w,w*0.4,d), halo=exp(-d*mix(9.0,4.5,heat))*(1.0-smoothstep(0.7,1.0,abs(UV.y)));
	float twig=smoothstep(0.035,0.0,abs(vnoise(vec3(x*1.6,UV.y*3.0,s))-0.5))*smoothstep(0.8,0.1,d)*0.5*(1.0-COLOR.r); // 枝分かれした細いひび
	vec3 c=mix(col,vec3(1.0),0.35+0.4*heat)*(line+twig*0.5)*(0.5+1.6*heat)+col*halo*(0.10+0.55*heat); ALBEDO=enc_add(c*on*ends); }
