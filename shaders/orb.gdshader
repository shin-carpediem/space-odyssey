shader_type spatial;
render_mode unshaded,blend_premul_alpha,depth_draw_never,cull_back,fog_disabled,shadows_disabled;
#include "haven.gdshaderinc"
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
// 球。hollow=0 なら光の塊、1 なら縁だけ光る衝撃の膜。boil=1 なら爆炎: 表面が沸き立ち、冷めた所から千切れて消える
uniform vec3 col; uniform float hollow=0.0; uniform float fade=1.0; uniform float grain=3.0; uniform float boil=0.0; uniform float seed=0.0;
varying vec3 p;
void vertex(){
	p=VERTEX+seed;
	VERTEX*=1.0+boil*(fbm(p*1.6+vec3(0.0,-TIME*0.6,0.0))-0.45)*0.55;
}
void fragment(){
	if(sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard; // 守りの円の中には描かない
	float f=clamp(dot(NORMAL,VIEW),0.0,1.0),n=fbm(p*grain+vec3(0.0,-TIME*1.7,TIME));
	float ball=pow(f,2.2)*1.6+pow(f,1.2)*smoothstep(0.45,0.7,n)*1.3;
	float film=pow(1.0-f,mix(2.6,9.0,boil))*mix(2.2,4.0,boil)*smoothstep(0.0,0.12,f)*(0.5+n)+smoothstep(0.52,0.72,n)*0.35*(1.0-boil);
	vec3 c=(col*mix(ball,film,hollow)*1.25+vec3(1.0)*pow(f,5.0)*1.5*(1.0-hollow))*fade;
	if(boil>0.5&&hollow<0.5){
		float heat=pow(f,0.8)*(0.3+n*1.4);                       // 芯ほど熱く、むらがある
		float cut=smoothstep(1.0-fade,1.0-fade+0.3,heat+fade*0.4); // 冷めた所から穴があく
		c=(col*heat*1.7+vec3(1.0,0.95,0.85)*pow(heat,3.0)*1.6*fade+col*col*0.35*(1.0-heat)*fade)*cut*(0.35+0.65*fade);
	}
	ALBEDO=enc(c); ALPHA=veil(c);
}
