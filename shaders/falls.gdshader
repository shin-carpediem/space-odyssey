shader_type spatial;
render_mode cull_disabled,depth_draw_never;
#include "screen.gdshaderinc"
// 滝の落ちる水。形と、幅の位置 (UV.x)・落ちた高さ (UV.y)・落ちるのにかかった秒 (UV2.x) は world/falls.gd の sheet が持つ。
// 模様は「落ち始めてからの秒」に沿って流すので、下ほど速く、縦に長く伸びる
global uniform float game_time;
uniform sampler2D tex:repeat_enable,filter_linear_mipmap;
float T(vec2 u){ return texture(tex,u).r; }
uniform float drop=60.2; uniform float mist=0.0; // 落ち口の高さ / 途中で霧にほどける強さ
varying vec3 q; // 水の厚さ / 奥の幕なら1 / 奥の幕を描く濃さ
void vertex(){ q=COLOR.rgb; q.b=1.0-q.g*smoothstep(90.0,130.0,length((MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz)); if(q.b<=0.0) VERTEX=vec3(0.0); } // 奥の幕は、離れると見分けられないので描かない
void fragment(){
	float x=UV.x, d=UV.y, s=UV2.x-game_time; float k=smoothstep(2.0,42.0,d); float seed=q.g*0.37;
	float sway=(textureLod(tex,vec2(x*0.012,UV2.x*0.05-game_time*0.04+seed),4.0).r-0.5)*6.0*k; // ゆれは大きくなめらかに。細かいと、筋が大理石の模様に見える
	float a=x+sway;
	float clump=T(vec2(a*0.045+0.4,s*0.11+seed)); a+=(clump-0.5)*2.2*k; // 塊になって落ちる水。落ちるにつれて、まわりの筋を引きよせてほどける
	float strand=T(vec2(a*0.05,s*0.022+seed)), run=T(vec2(a*0.15,s*0.075+seed)), thread=T(vec2(a*0.5+0.2,s*0.03+seed)); // 太い流れ / ちぎれる筋 / 細い糸
	float side=UV2.y*(1.0-0.1*smoothstep(0.0,drop,d))-abs(x)+(clump-0.5)*mix(4.0,11.0,k)-1.0; // 両端は、ちぎれながら細る
	float body=mix(q.r*0.75+0.12,0.62,k)+(strand-0.5)*mix(0.7,1.1,k)+(run-0.5)*mix(0.35,0.7,k)+(clump-0.5)*mix(0.2,1.3,k)-0.1*k;
	float veil_=max(smoothstep(0.12,0.75,body),smoothstep(0.5,0.75,thread)*smoothstep(-0.35,0.25,body)*0.55*max(q.r,k)*smoothstep(1.0,6.0,side))*smoothstep(-0.5,3.5,side); // 塊のすき間には、細い糸だけが落ちる
	float thaw=mist*smoothstep(0.15,0.72,d/drop); veil_*=1.0-thaw*smoothstep(0.75,0.35,strand*0.5+clump*0.5+0.12-thaw*0.25); veil_*=1.0-0.93*thaw; // 高い滝は、落ちるにつれて霧へほどける
	float white=clamp(k*0.75+smoothstep(0.35,0.75,run)*mix(0.35,0.5,k),0.0,1.0);
	float lip=smoothstep(-6.0,0.0,d); white=mix(white*0.35*lip,white,smoothstep(-1.0,2.0,d)); // 上の川は暗く澄む
	vec3 c=mix(mix(vec3(0.05,0.13,0.14),vec3(0.17,0.21,0.22),smoothstep(-0.5,1.5,d)),vec3(0.50,0.555,0.585)*(0.35+0.75*run+0.35*clump),white);
	float foot=smoothstep(drop+2.0,drop-4.0,d+(clump-0.5)*9.0); // 足もとは水煙へほどけて消える
	ALBEDO=enc(c); BACKLIGHT=vec3(0.18)*white; ROUGHNESS=mix(0.12,0.85,white); SPECULAR=0.5;
	ALPHA=clamp(veil_*mix(mix(0.42,0.8,white),0.93,k*strand)*foot,0.0,1.0)*mix(0.9,1.0,step(0.0,d))*q.b;
	NORMAL=normalize(NORMAL+(VIEW_MATRIX*MODEL_MATRIX*vec4((strand-0.5)*1.2+(run-0.5)*0.9,0.0,0.0,0.0)).xyz);
}
