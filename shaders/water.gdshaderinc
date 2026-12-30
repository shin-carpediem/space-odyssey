// 海と、地球の滝つぼ (POOL) の水
global uniform float game_time; global uniform float wetness;
#include "noise.gdshaderinc"
#include "fog.gdshaderinc"
uniform vec3 col; uniform float falls=1.0; uniform float lava=0.0;
#ifdef POOL
uniform vec3 spout=vec3(19.0,31.0,0.0); // 水の落ちる所: 幅の半分と z、両端が手前へ曲がる強さ
const vec3 GLINT=vec3(0.30,0.42,0.46); const float CLOUDY=0.2; // 滝つぼは浅いので、同じ深さでも早く暗くなる
#else
const vec3 GLINT=vec3(0.5,0.72,1.0); const float CLOUDY=0.07;
#endif
uniform sampler2D depth_tex:hint_depth_texture,filter_nearest;
varying vec3 lp;
#ifndef POOL
varying float dry; // 目が海面より上なら正
void vertex(){ lp=VERTEX; dry=length((inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.0)).xyz)-length(VERTEX); }
#else
void vertex(){ lp=VERTEX; }
#endif
#ifdef POOL
uniform sampler2D tex:repeat_enable,filter_linear_mipmap;
float nz(vec3 p){ return texture(tex,p.xz*0.1+p.y*0.07).r; } // 滝つぼは目の前で画面を埋めるので、模様を計算せず画像から読む
float wave(vec3 p,float t){ return nz(p*0.22+t*0.5)*0.7+nz(p*0.9-t*0.7)*0.22; }
#else
float nz(vec3 p){ return vnoise(p); }
float wave(vec3 p,float t){ return vnoise(p*0.045+t*0.25)*1.6+vnoise(p.yzx*0.17+t*0.5)*0.55+vnoise(p*0.6-t*0.8)*0.18+vnoise(p.zxy*2.1+t*1.3)*0.05; }
#endif
void fragment(){
#ifndef POOL
	if(dry>0.0&&!FRONT_FACING) discard; // 星の裏側の海。水平線のきわでは海の底に隠れず、手前の海の上に灰色の帯になって重なる。海の中から見上げる面は残す
#endif
	float d=length(VERTEX); float t=game_time*0.7; float near=smoothstep(1400.0,30.0,d);
	vec3 e=vec3(0.25+d*0.004,0.0,0.0); float w0=wave(lp,t);
#ifdef POOL
	vec3 g=vec3(wave(lp+e.xyy,t)-w0,0.0,wave(lp+e.yyx,t)-w0); // 水平な面なので、縦の傾きは要らない
	vec3 up=vec3(0.0,1.0,0.0); // 滝の節の座標
	float fall=lp.z-spout.y-spout.z*lp.x*lp.x; float foot=length(vec2(max(abs(lp.x)-spout.x,0.0),fall/sqrt(1.0+4.0*spout.z*spout.z*lp.x*lp.x))); float churn=0.0; if(falls>0.0&&foot<31.0) churn=falls*smoothstep(26.0,1.0,foot+(nz(lp*0.5+t*0.6)-0.5)*14.0); // 水の落ちる所から広がる泡
	g+=vec3(lp.x-clamp(lp.x,-spout.x,spout.x),0.0,fall)/max(foot,0.5)*cos(foot*1.7-t*4.5)*0.06*falls*smoothstep(34.0,6.0,foot); // さざ波の輪
#else
	vec3 g=vec3(wave(lp+e.xyy,t),wave(lp+e.yxy,t),wave(lp+e.yyx,t))-w0;
	vec3 up=normalize(lp);
#endif
	g-=up*dot(g,up);
	NORMAL=normalize(NORMAL-(VIEW_MATRIX*vec4(mat3(MODEL_MATRIX)*g,0.0)).xyz/e.x*0.45*near);
	float z=texture(depth_tex,SCREEN_UV).r; float ndc=z;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc=z*2.0-1.0;
#endif
	vec4 b=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,ndc,1.0);
	float thick=max(-b.z/b.w+VERTEX.z,0.0); if(z<=0.0) thick=1e4;
	float f=pow(1.0-abs(dot(NORMAL,VIEW)),4.0);
	float deep=(1.0-exp(-thick*CLOUDY))*smoothstep(6000.0,2000.0,d); // 遠くでは奥行きの刻みが粗く、深さが段々になって縞に見える。離れた海は深さを読まず、これまでと同じ明るい青で塗る
	vec3 wc=mix(col*1.1+vec3(0.0,0.04,0.03),col*0.3,deep); // 深い所ほど暗い藍に沈む
	float foam=smoothstep(1.3,0.0,thick)*smoothstep(0.35,0.65,nz(lp*1.6+t)+0.25*sin(thick*5.0-t*3.0))*smoothstep(250.0,60.0,d);
#ifndef POOL
	foam+=smoothstep(1.55,1.95,w0)*smoothstep(0.5,0.75,nz(lp*0.9-t*0.6))*0.3*smoothstep(500.0,30.0,d); // 白波は細くちぎれる
#else
	foam*=0.5; if(churn>0.0){ // 泡: 落ちる所だけ濃く、外へは網の目になり、糸に痩せて消える
		float a=textureLod(tex,lp.xz*0.03-vec2(0.0,t*0.03),4.0).r, b=textureLod(tex,lp.xz*0.085+vec2(a*0.25,-t*0.06),4.0).r; // 粗い画像を読み、線をなめらかにつなげる
		float px=length(fwidth(lp)); float net=smoothstep(0.03+0.10*churn+0.2*px,0.0,min(abs(a-0.5),abs(b-0.5)*0.6))/(1.0+2.0*px); // 離れて線が画素より細くなる分は、太く薄くする
		foam+=max(smoothstep(0.8,1.25,churn+(b-0.5)*1.4+(a-0.5)*1.2)*(0.35+0.8*b),net*smoothstep(0.0,0.6,churn)*0.5);
	}
#endif
	if(wetness>0.0) foam+=wetness*smoothstep(0.78,0.95,nz(lp*3.5+vec3(0.0,t*9.0,0.0)))*0.35*near*(1.0-lava); // 雨粒が水面を叩く
	ALBEDO=mix(mix(wc,haze_col*GLINT*0.85,f*0.65*atmo_amount),vec3(0.9),clamp(foam,0.0,1.0)*(1.0-lava));
	ROUGHNESS=mix(mix(0.07,0.6,foam),0.9,lava); SPECULAR=0.6;
	ALPHA=max(mix(clamp(0.18+deep*0.8+f*0.5+foam,0.0,1.0),1.0,smoothstep(300.0,1200.0,d)),lava);
	if(lava>0.0){
		float k=fbm(lp*0.03+t*0.05), k2=fbm(lp*0.35+k*3.0);
		EMISSION=lava*mix(vec3(0.10,0.01,0.0),vec3(3.5,0.8,0.1),smoothstep(0.45,0.62,k*0.55+k2*0.45));
	}
	FOG=haze(d);
	ALBEDO=enc(ALBEDO); EMISSION=enc(EMISSION);
}
