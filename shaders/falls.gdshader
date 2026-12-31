shader_type spatial;
render_mode cull_disabled,depth_draw_never;
#include "screen.gdshaderinc"
// 滝の落ちる水。形と、幅の位置 (UV.x)・落ちた高さ (UV.y)・落ちるのにかかった秒 (UV2.x) は world/falls.gd の sheet が持つ。
// 模様は「落ち始めてからの秒」に沿って流すので、下ほど速く、縦に長く伸びる
global uniform float game_time; global uniform vec3 haze_col; global uniform float atmo_amount;
uniform sampler2D tex:repeat_enable,filter_linear_mipmap;
float T(vec2 u){ return texture(tex,u).r; }
uniform float drop=60.2; uniform float mist=0.0; uniform float bright=0.0; // 落ち口の高さ / 途中で霧にほどける強さ / 日陰でも白く見えるよう、水を厚く明るくする
varying vec3 q; // 水の厚さ / 奥の幕なら1 / 奥の幕を描く濃さ
void vertex(){ q=COLOR.rgb; float far=length((MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz); q.b=1.0-q.g*smoothstep(90.0,130.0,far); if(q.b<=0.0) VERTEX=vec3(0.0);
	else VERTEX+=normalize((vec4(-MODELVIEW_MATRIX[3].xyz,0.0)*MODELVIEW_MATRIX).xyz-VERTEX)*min(0.9,far*0.12)*smoothstep(0.0,4.0,UV.y); } // 奥の幕は、離れると見分けられないので描かない。落ちる水は、目のほうへ少し寄せる。画面での場所は変わらず、岩の網の角が水を突き抜けて、ぎざぎざに切ることがなくなる。長く寄せると、すぐ手前の岩まで水に隠れる
void fragment(){
	float x=UV.x, d=UV.y, s=UV2.x-game_time; float k=smoothstep(2.0,42.0,d); float seed=q.g*0.37;
	float sway=(textureLod(tex,vec2(x*0.012,UV2.x*0.05-game_time*0.04+seed),4.0).r-0.5)*6.0*k; // ゆれは大きくなめらかに。細かいと、筋が大理石の模様に見える
	float a=x+sway;
	float clump=T(vec2(a*0.045+0.4,s*0.11+seed)); a+=(clump-0.5)*2.2*k; // 塊になって落ちる水。落ちるにつれて、まわりの筋を引きよせてほどける
	float strand=T(vec2(a*0.05,s*0.022+seed)), run=T(vec2(a*0.15,s*0.075+seed)), thread=T(vec2(a*0.5+0.2,s*0.03+seed)); // 太い流れ / ちぎれる筋 / 細い糸
	float side=UV2.y*(1.0-0.1*smoothstep(0.0,drop,d))-abs(x)+(clump-0.5)*mix(4.0,11.0,k)-1.0; // 両端は、ちぎれながら細る
	float body=mix(q.r*0.75+0.12,0.62,k)+(strand-0.5)*mix(0.7,1.1,k)+(run-0.5)*mix(0.35,0.7,k)+(clump-0.5)*mix(0.2,1.3,k)-0.1*k;
	body+=0.22*bright; float veil_=max(smoothstep(0.12,0.75,body),smoothstep(0.5,0.75,thread)*smoothstep(-0.35,0.25,body)*0.55*max(q.r,k)*smoothstep(1.0,6.0,side))*smoothstep(-0.5,3.5,side); // 塊のすき間には、細い糸だけが落ちる
	veil_*=smoothstep(0.0,min(2.5,UV2.y*0.5),UV2.y-abs(x)); // 網の端まで来たら、必ず透けきる。残ると、網の角がぎざぎざに見える
	veil_*=mix(1.0,smoothstep(0.02,0.3,abs(dot(NORMAL,VIEW))),smoothstep(0.0,4.0,d)); // 幕が横を向いて裏へ回りこむ所も、固い線にせず薄れさせる
	float thaw=mist*smoothstep(0.15,0.72,d/drop); veil_*=1.0-thaw*smoothstep(0.75,0.35,strand*0.5+clump*0.5+0.12-thaw*0.25); veil_*=1.0-0.93*thaw; // 高い滝は、落ちるにつれて霧へほどける
	float white=clamp(k*0.75+smoothstep(0.35,0.75,run)*mix(0.35,0.5,k),0.0,1.0);
	float lip=smoothstep(-6.0,0.0,d); white=mix(white*0.35*lip,white,smoothstep(-1.0,2.0,d)); // 上の川は暗く澄む
	vec3 c=mix(mix(vec3(0.05,0.13,0.14),vec3(0.17,0.21,0.22),smoothstep(-0.5,1.5,d)),vec3(0.50,0.555,0.585)*(0.35+0.75*run+0.35*clump)*(1.0+0.7*bright),white);
	float foot=smoothstep(drop+2.0,drop-4.0,d+(clump-0.5)*9.0); // 足もとは水煙へほどけて消える
	ALBEDO=enc(c); BACKLIGHT=vec3(0.18)*white; ROUGHNESS=mix(0.12,0.85,white); SPECULAR=0.5;
	ALPHA=clamp(veil_*mix(mix(0.42,0.8,white),0.93,k*strand)*foot,0.0,1.0)*mix(0.9,1.0,step(0.0,d))*q.b;
	NORMAL=normalize(NORMAL+(VIEW_MATRIX*MODEL_MATRIX*vec4((strand-0.5)*1.2+(run-0.5)*0.9,0.0,0.0,0.0)).xyz);
	if(d<0.0){ // 上の川: 岸の浅瀬は川底の色が透け、真ん中は深く暗い。さざ波と泡の筋が、落ち口へ向かって流れる
		float e=abs(x)/max(UV2.y-4.0,0.5), over=smoothstep(-3.0,0.0,d), hurry=smoothstep(-45.0,-2.0,d);
		float r1=T(vec2(x*0.11,(d-game_time*2.6)*0.035)), r2=T(vec2(x*0.043+0.3,(d-game_time*1.7)*0.016)), r3=T(vec2(x*0.4,(d-game_time*3.4)*0.13));
		float deep=smoothstep(1.0,0.45,e+(r2-0.5)*0.35);
		vec3 w=mix(vec3(0.085,0.10,0.06),vec3(0.010,0.040,0.045),deep)*(0.7+0.6*r2);
		w=mix(w,haze_col*vec3(0.55,0.75,0.8),(0.05+0.5*pow(1.0-abs(dot(NORMAL,VIEW)),4.0))*smoothstep(0.35,0.7,r1)*atmo_amount); // さざ波が空を映す
		float foam=smoothstep(0.62-0.14*hurry,0.9-0.1*hurry,r1*0.7+r3*0.3)*(0.3+0.4*hurry);
		w=mix(w,vec3(0.5,0.56,0.58),foam);
		ALBEDO=mix(enc(w),ALBEDO,over); ALPHA=mix(mix(0.5,0.97,deep)*smoothstep(1.04,0.86,e)*smoothstep(0.0,0.3,q.r),ALPHA,over); ROUGHNESS=mix(0.16+0.6*foam,ROUGHNESS,over); BACKLIGHT*=over;
		NORMAL=normalize(mix(normalize((VIEW_MATRIX*MODEL_MATRIX*vec4((r1-0.5)*0.35+(r3-0.5)*0.2,1.0,(r1-0.5)*0.5,0.0)).xyz),NORMAL,over));
	}
}
