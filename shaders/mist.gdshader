shader_type spatial;
// 画面全体に一度だけ重ねる、地球の朝・夕・夜の空気。奥行きを読むので、地面も木も岩も建物も同じ靄に沈む。
// 低い所にたまる靄と、遠いほど背後の空の色に溶ける空気の二つ。
render_mode unshaded,blend_mix,depth_draw_never,depth_test_disabled,fog_disabled,cull_disabled,shadows_disabled;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "air.gdshaderinc"
global uniform float game_time;
uniform sampler2D depth_tex:hint_depth_texture,filter_nearest;
uniform float r=4000.0; uniform float eye_h=10.0; uniform float sea_h=-50.0; // 高さはどれも、靄の底 (あたりの谷底) から
uniform vec3 eye; uniform float low=0.0; uniform float far=0.0; uniform vec4 town[2]; uniform float town_d[2]; // eye: 星の中心から見た目の位置。town: 夜の街の向きと明るさ
const float H=13.0; const float S=8.0; // 靄が、谷底から上へ薄れる高さと、谷底より低い所 (掘った穴の中) へ薄れる深さ
float mass(float h){ return h>0.0?H*(1.0-exp(-h/H)):S*(exp(h/S)-1.0); } // 谷底から高さ h までにたまる靄
void vertex(){ POSITION=vec4(VERTEX.xy,0.5,1.0); }
void fragment(){
	float z=texture(depth_tex,SCREEN_UV).r; float ndc=z;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc=z*2.0-1.0;
#endif
	vec4 q=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,ndc,1.0); vec3 v=q.xyz/q.w; float len=length(v); vec3 d=normalize((INV_VIEW_MATRIX*vec4(v/len,0.0)).xyz);
	if(z<=1e-7) len=1e5;
	float mu=dot(d,sky_up); float bow=(1.0-mu*mu)/(2.0*r); // 地面は丸いので、水平に見ても視線は靄の上へ抜けていく
	float di=mu*mu-4.0*bow*(eye_h-sea_h); if(mu<0.0&&di>0.0) len=min(len,2.0*(eye_h-sea_h)/(sqrt(di)-mu)); // 海は水面まで
	float thing=smoothstep(3500.0,3000.0,len); float l=min(len,2600.0);
	vec3 flow=vec3(game_time*0.012,0.0,game_time*0.007); vec2 n=vec2(vnoise((eye+d*l*0.12)*0.011+flow),vnoise((eye+d*l*0.6)*0.011+flow)); // 靄はむらになって、ゆっくり流れる。手前と奥の二か所だけ調べる
	float sum=0.0, t0=0.0, h0=eye_h, a=mass(eye_h);
	for(int i=1;i<=4;i++){ // 高さが直線で変わるとみなした区間ごとに、上下の端までにたまる靄の差から濃さを解く。水平な視線では、その高さの濃さを使う
		float k=float(i)*0.25; float t1=l*k*k; float h1=eye_h+mu*t1+bow*t1*t1; float dh=h1-h0; float b=mass(h1); float e=(a+b)*0.5;
		sum+=(abs(dh)<0.26?1.0-max(e/H,-e/S):(b-a)/dh)*(t1-t0)*(0.35+1.3*(i<3?n.x:n.y)); t0=t1; h0=h1; a=b;
	}
	float m=1.0-exp(-sum*low); float f=(1.0-exp(-len*far))*thing;
	vec3 hd=normalize(d-sky_up*mu+sky_up*0.05); vec3 c=earth_air(hd); float al=1.0-(1.0-m)*(1.0-f);
	c+=vec3(0.0118,0.0172,0.0225)*smoothstep(0.05,-0.25,dot(sky_up,air_sun))*m*(1.0-f)/max(al,1e-4)*smoothstep(9e4,3e3,len); // 夜の谷の靄は、月明かりを受けて空より白い
	vec3 add=vec3(0.0);
	for(int i=0;i<2;i++) if(town[i].w>0.0){ // 街の灯が、街の上の空気をほのかに照らす。手前の山は影になる
		float g=dot(d,town[i].xyz); add+=vec3(1.0,0.60,0.30)*town[i].w*(0.65*exp((g-1.0)*60.0)+0.35*exp((g-1.0)*9.0))*exp(-max(mu,0.0)*7.0)*smoothstep(town_d[i]*1.1,town_d[i]*1.6,len); }
	float glow=1.0-exp(-add.r*2.2); ALPHA=1.0-(1.0-al)*(1.0-glow); ALBEDO=enc((c*al*(1.0-glow)+(c+add)*glow)/max(ALPHA,1e-4));
}
