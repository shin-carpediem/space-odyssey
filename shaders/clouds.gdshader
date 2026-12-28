shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
#include "screen.gdshaderinc"
global uniform float game_time;
#include "noise.gdshaderinc"
uniform vec3 sun; uniform vec3 tint=vec3(1.0); uniform float cover=0.5; uniform float seed;
varying vec3 dir;
void vertex(){ dir=normalize(VERTEX); }
void fragment(){
	vec3 p=dir*5.0+seed+game_time*0.003;
	float n=fbm(p+fbm(p*2.0)*0.9); float fine=fbm(p*7.0+n*2.0);   // 大きなかたまりの縁を、細かなちぎれ雲でほぐす
	float wisp=fbm(p*31.0+fine*3.0); n+=(fine-0.5)*0.34+(wisp-0.5)*0.12;
	float a=smoothstep(0.96-cover,1.5-cover,n+0.04);
	float e=dot(normalize(dir),sun); float day=smoothstep(-0.15,0.35,e);
	float lit=clamp(0.5+(n-fbm(p+sun*0.12))*3.5,0.0,1.0); // 太陽の側が明るく、反対側と厚い底は陰る
	vec3 warm=mix(vec3(1.0,0.5,0.28),vec3(1.0),smoothstep(0.0,0.4,e)); // 朝夕は茜色
	ALBEDO=tint*warm*(0.02+day*0.74)*mix(0.42,1.0,lit)*mix(1.0,0.55,smoothstep(0.25,1.0,a))*(0.72+0.34*fine+0.22*wisp);   // 厚い所ほど底が陰る
	if(!FRONT_FACING){ // 地上から見上げる雲: 薄い雲は空の光を通すので、底も煤けた黒にはならない
		vec3 low=mix(vec3(1.0,0.62,0.42),vec3(1.0),smoothstep(0.02,0.35,e)); float up_lit=smoothstep(-0.2,0.25,e);
		ALBEDO=tint*(vec3(0.30,0.35,0.44)*mix(1.0,0.72,smoothstep(0.3,1.0,a))+low*0.50*lit*mix(1.0,0.6,smoothstep(0.3,1.0,a)))*up_lit*(0.85+0.3*fine)+vec3(0.020,0.026,0.040);
	}
	ALPHA=a*0.85*smoothstep(30.0,350.0,length(VERTEX));
	if(FRONT_FACING) ALPHA*=smoothstep(0.52,0.76,abs(dot(normalize(NORMAL),VIEW))); // 外から見るとき、星の縁より外へはみ出す雲は消す。残すと輪郭にぼろ布がまとわりつく
	ALBEDO=enc(ALBEDO);
}
