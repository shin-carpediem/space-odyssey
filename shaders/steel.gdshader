shader_type spatial;
render_mode cull_back;
#include "haven.gdshaderinc"
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
// 鋼の刃。UV.x が鎬(0)から刃先(1)。空を映せない描画なので、空・地平・地面の映り込みを式で作る
global uniform vec3 sky_up; global uniform vec3 sky_col;
uniform float gone=0.0; // 1 へ向けて、根もとの側から塵芥になって崩れる
uniform float dark=0.0; // 鎬より峰の側に残す、黒い鍛え肌
varying vec3 p; varying float size;
void vertex(){ p=VERTEX; size=length(MODEL_MATRIX[1].xyz); }
void fragment(){
	if(sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard; // 守りの円の中には描かない
	float left=fbm(p*vec3(60.0,18.0,60.0))*0.5+p.y*0.6-gone*1.15; if(gone>0.0&&left<0.0) discard;
	float e=UV.x; float near=clamp(1.0-fwidth(p.x)*500.0,0.0,1.0); // 研ぎ目が画素より細かくなる距離では消す。ちらつかない
	float wave=fbm(p*vec3(18.0,5.0,18.0)); // 手で鍛えた面のゆるいうねり。平らな面にも映り込みの濃淡が出る
	float grind=vnoise(vec3(p.x*700.0,p.y*0.8,p.z*700.0))*0.6+vnoise(vec3(p.x*260.0,p.y*2.6,p.z*260.0))*0.4; // 研ぎ目は刃の長さに沿う
	float pit=smoothstep(0.62,0.75,fbm(p*150.0));
	float scale=dark*smoothstep(0.5,0.4,e+(fbm(p*34.0)-0.5)*0.3); // 黒い鍛え肌と研いだ面の境はがたつく
	float ham=smoothstep(-0.015,0.015,e-0.72-0.07*(vnoise(vec3(p.y*46.0,3.0,1.0))-0.5)-0.03*sin(p.y*120.0)); // 刃文: 焼きの入った刃先は白く曇る
	float edge=smoothstep(0.955,0.985,e);
	vec3 c=mix(vec3(0.20,0.215,0.24),vec3(0.42,0.44,0.46),ham)*(0.9+0.2*grind*near);
	float ro=mix(0.2,0.42,ham)+(grind-0.5)*0.14*near;
	c=mix(c,vec3(0.035,0.033,0.032)*(0.5+1.2*fbm(p*90.0)),scale); ro=mix(ro,0.75,scale);
	c*=1.0-0.45*pit*near*(0.25+0.75*scale);
	c=mix(c,vec3(0.75,0.78,0.8),edge); ro=mix(ro,0.12,edge);
	vec3 n=bump(NORMAL,VERTEX,size*(wave*0.006+((grind-0.5)*0.0004-pit*0.0006*scale)*near));
	float t=dot((INV_VIEW_MATRIX*vec4(reflect(-VIEW,n),0.0)).xyz,sky_up); float w=0.04+ro*0.5; // 粗い面ほど、映り込みの地平がぼける
	vec3 sky=dec(sky_col);
	vec3 env=mix(sky*vec3(0.5,0.62,0.9),sky*1.5,smoothstep(w*2.0+0.5,0.0,t)); // 頭上は青く、地平は白い
	env=mix(env,sky*vec3(0.13,0.115,0.09),smoothstep(w*0.5,-w,t)); // 地面は暗い
	float f=mix(0.5,1.0,pow(1.0-clamp(dot(n,VIEW),0.0,1.0),5.0));
	float ashy=gone>0.0?smoothstep(0.12,0.0,left):0.0; c=mix(c,vec3(0.05,0.05,0.055),ashy); ro=mix(ro,0.95,ashy); // 崩れる縁は、灰の色にくすむ
	ALBEDO=enc(c); METALLIC=0.35; ROUGHNESS=clamp(ro,0.08,1.0); SPECULAR=0.5; NORMAL=n;
	EMISSION=enc(env*f*mix(1.0,0.12,scale)*(1.0-ro*0.6)*(1.0-ashy));
}
