shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
#include "screen.gdshaderinc"
global uniform float game_time; global uniform float earthly;
#include "noise.gdshaderinc"
uniform vec3 sun; uniform vec3 tint=vec3(1.0); uniform float cover=0.5; uniform float seed;
uniform float sea=0.0; // 海面の半径。海がなければ 0
varying vec3 dir; varying vec3 at; varying vec3 eye;
void vertex(){ dir=normalize(VERTEX); at=VERTEX; eye=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.0)).xyz; }
void fragment(){
	if(sea>0.0){ // 水平線の向こうの雲。海は奥行きを書かないので、視線が先に海面へ当たる所では、ここで消す
		vec3 way=at-eye; float far=length(way); float b=dot(eye,way)/far, c=dot(eye,eye)-sea*sea, k=b*b-c; if(c>0.0&&b<0.0&&k>0.0&&-b-sqrt(k)<far) discard;
	}
	vec3 p=dir*5.0+seed+game_time*0.003;
	float n=fbm(p+fbm(p*2.0)*0.9); float fine=fbm(p*7.0+n*2.0);   // 大きなかたまりの縁を、細かなちぎれ雲でほぐす
	float wisp=fbm(p*31.0+fine*3.0); n+=(fine-0.5)*0.34+(wisp-0.5)*0.12;
	float a=smoothstep(0.96-cover,1.5-cover,n+0.04);
	float e=dot(normalize(dir),sun); float day=smoothstep(-0.15,0.35,e);
	float thin=1.0;
	if(a>0.0){ // 雲のない所では、陰りを調べない
		float lit=clamp(0.5+(n-fbm(p+sun*0.12))*3.5,0.0,1.0); // 太陽の側が明るく、反対側と厚い底は陰る
		if(!FRONT_FACING){ // 地上から見上げる雲: 薄い雲は空の光を通すので、底も煤けた黒にはならない
			vec3 low=mix(vec3(1.0,0.62,0.42),vec3(1.0),smoothstep(0.02,0.35,e)); float up_lit=smoothstep(-0.2,0.25,e);
			ALBEDO=tint*(mix(vec3(0.40,0.31,0.36),vec3(0.30,0.35,0.44),smoothstep(0.05,0.35,e))*mix(1.0,0.72,smoothstep(0.3,1.0,a))+low*0.50*lit*mix(1.0,0.6,smoothstep(0.3,1.0,a)))*up_lit*(0.85+0.3*fine)+vec3(0.005,0.007,0.015);
			thin=mix(1.0,mix(0.35,1.0,up_lit),earthly); // 地球の夜は雲も薄れ、星が透ける
		}else{
			vec3 warm=mix(vec3(1.0,0.5,0.28),vec3(1.0),smoothstep(0.0,0.4,e)); // 朝夕は茜色
			ALBEDO=tint*warm*(0.02+day*0.74)*mix(0.42,1.0,lit)*mix(1.0,0.55,smoothstep(0.25,1.0,a))*(0.72+0.34*fine+0.22*wisp);   // 厚い所ほど底が陰る
		}
	}
	ALPHA=a*0.85*thin*smoothstep(30.0,350.0,length(VERTEX));
	if(FRONT_FACING) ALPHA*=smoothstep(0.52,0.76,abs(dot(normalize(NORMAL),VIEW))); // 外から見るとき、星の縁より外へはみ出す雲は消す。残すと輪郭にぼろ布がまとわりつく
	ALBEDO=enc(ALBEDO);
}
