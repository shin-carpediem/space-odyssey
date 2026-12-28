shader_type spatial;
render_mode cull_disabled;
global uniform float game_time; global uniform float wetness;
#include "noise.gdshaderinc"
#include "fog.gdshaderinc"
uniform vec3 col; uniform float lava=0.0;
uniform sampler2D depth_tex:hint_depth_texture,filter_nearest;
varying vec3 lp;
void vertex(){ lp=VERTEX; }
float wave(vec3 p,float t){ return vnoise(p*0.045+t*0.25)*1.6+vnoise(p.yzx*0.17+t*0.5)*0.55+vnoise(p*0.6-t*0.8)*0.18+vnoise(p.zxy*2.1+t*1.3)*0.05; }
void fragment(){
	float d=length(VERTEX); float t=game_time*0.7; float near=smoothstep(1400.0,30.0,d);
	vec3 e=vec3(0.25+d*0.004,0.0,0.0); float w0=wave(lp,t);
	vec3 g=vec3(wave(lp+e.xyy,t),wave(lp+e.yxy,t),wave(lp+e.yyx,t))-w0;
	vec3 up=normalize(lp); g-=up*dot(g,up);
	NORMAL=normalize(NORMAL-(VIEW_MATRIX*vec4(mat3(MODEL_MATRIX)*g,0.0)).xyz/e.x*0.45*near);
	float z=texture(depth_tex,SCREEN_UV).r; float ndc=z;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc=z*2.0-1.0;
#endif
	vec4 b=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,ndc,1.0);
	float thick=max(-b.z/b.w+VERTEX.z,0.0); if(z<=0.0) thick=1e4;
	float f=pow(1.0-abs(dot(NORMAL,VIEW)),4.0);
	float deep=(1.0-exp(-thick*0.07))*smoothstep(6000.0,2000.0,d); // 遠くでは奥行きの刻みが粗く、深さが段々になって縞に見える。離れた海は深さを読まず、これまでと同じ明るい青で塗る
	vec3 wc=mix(col*1.1+vec3(0.0,0.04,0.03),col*0.3,deep); // 深い所ほど暗い藍に沈む
	float foam=smoothstep(1.3,0.0,thick)*smoothstep(0.35,0.65,vnoise(lp*1.6+t)+0.25*sin(thick*5.0-t*3.0))*smoothstep(250.0,60.0,d);
	foam+=smoothstep(1.55,1.95,w0)*smoothstep(0.5,0.75,vnoise(lp*0.9-t*0.6))*0.3*smoothstep(500.0,30.0,d); // 白波は細くちぎれる
	foam+=wetness*smoothstep(0.78,0.95,vnoise(lp*3.5+vec3(0.0,t*9.0,0.0)))*0.35*near*(1.0-lava); // 雨粒が水面を叩く
	ALBEDO=mix(mix(wc,haze_col*vec3(0.5,0.72,1.0)*0.85,f*0.65*atmo_amount),vec3(0.9),clamp(foam,0.0,1.0)*(1.0-lava));
	ROUGHNESS=mix(mix(0.07,0.6,foam),0.9,lava); SPECULAR=0.6;
	ALPHA=max(mix(clamp(0.18+deep*0.8+f*0.5+foam,0.0,1.0),1.0,smoothstep(300.0,1200.0,d)),lava);
	float k=fbm(lp*0.03+t*0.05), k2=fbm(lp*0.35+k*3.0);
	EMISSION=lava*mix(vec3(0.10,0.01,0.0),vec3(3.5,0.8,0.1),smoothstep(0.45,0.62,k*0.55+k2*0.45));
	FOG=haze(d);
	ALBEDO=enc(ALBEDO); EMISSION=enc(EMISSION);
}
