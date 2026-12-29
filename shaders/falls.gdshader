shader_type spatial;
render_mode cull_disabled,depth_draw_never;
#include "screen.gdshaderinc"
// 滝の落ちる水。形と、幅の位置 (UV.x)・落ちた高さ (UV.y)・落ちるのにかかった秒 (UV2.x) は world/falls.gd の sheet が持つ。
// 模様は「落ち始めてからの秒」に沿って流すので、下ほど速く、縦に長く伸びる
global uniform float game_time;
uniform sampler2D tex:repeat_enable,filter_linear_mipmap;
float T(vec2 u){ return texture(tex,u).r; }
varying vec3 q; // 水の厚さ / 奥の幕なら1
void vertex(){ q=COLOR.rgb; }
void fragment(){
	float x=UV.x, d=UV.y, s=UV2.x-game_time; float k=smoothstep(2.0,42.0,d); float seed=q.g*0.37;
	float sway=(textureLod(tex,vec2(x*0.012,UV2.x*0.05-game_time*0.04+seed),4.0).r-0.5)*6.0*k; // ゆれは大きくなめらかに。細かいと、筋が大理石の模様に見える
	float a=x+sway;
	float strand=T(vec2(a*0.05,s*0.008+seed)), run=T(vec2(a*0.17,s*0.018+seed)), clump=T(vec2(a*0.06+0.4,s*0.06+seed)); // clump: 塊になって落ちる水の頭
	float side=UV2.y*(1.0-0.1*smoothstep(0.0,61.0,d))-abs(x)+(clump-0.5)*mix(4.0,11.0,k)-1.0; // 両端は、ちぎれながら細る
	float body=mix(q.r*0.75+0.12,0.62,k)+(strand-0.5)*mix(0.7,1.1,k)+(run-0.5)*mix(0.35,0.7,k)+(clump-0.5)*0.6*k;
	float veil_=smoothstep(0.12,0.75,body)*smoothstep(-0.5,3.5,side);
	float white=clamp(k*0.75+smoothstep(0.35,0.75,run)*mix(0.35,0.5,k),0.0,1.0);
	float lip=smoothstep(-14.0,0.0,d); white=mix(white*0.35*lip,white,smoothstep(-1.0,2.0,d)); // 上の川は暗く澄む
	vec3 c=mix(vec3(0.05,0.13,0.14),vec3(0.50,0.555,0.585)*(0.35+0.75*run+0.35*clump),white);
	float foot=smoothstep(61.5,52.0,d+(clump-0.5)*11.0); // 足もとは水煙へほどけて消える
	ALBEDO=enc(c); BACKLIGHT=vec3(0.18)*white; ROUGHNESS=mix(0.12,0.85,white); SPECULAR=0.5;
	ALPHA=clamp(veil_*mix(mix(0.42,0.8,white),0.93,k*strand)*foot,0.0,1.0)*mix(0.9,1.0,step(0.0,d));
	NORMAL=normalize(NORMAL+(VIEW_MATRIX*MODEL_MATRIX*vec4((strand-0.5)*1.2+(run-0.5)*0.9,0.0,0.0,0.0)).xyz);
}
