shader_type spatial;
render_mode cull_disabled,shadows_disabled;
#include "noise.gdshaderinc"
#include "screen.gdshaderinc"
#include "haven.gdshaderinc"
// 海に大きな物が落ちたときに広がる、波の輪 (magic/crash.gd)。星の丸みに沿って走り、低くなって消える
uniform vec3 col; uniform float age=0.0; uniform float rad=1.0; uniform float big=1.0; uniform float reach=1.0;
uniform float shore[48]; // 向きごとの、岸までの距離 (Crash.RAYS)
varying float crest; varying vec3 lp; varying float fade; varying float room; // room: 岸までの残り
float land(float a){ float x=fract(a/6.28319)*48.0; int i=int(x); return mix(shore[i%48],shore[(i+1)%48],fract(x)); }
vec3 on(float a,float y){ // 向き a、断面 y の点。rad は星の中心から海面まで
	float far=big*0.5+reach*(1.0-exp(-age*0.55)), w=big*(0.28+0.05*age), h=big*0.42*exp(-age*0.5)*smoothstep(0.0,0.35,age);
	h*=smoothstep(0.0,big*0.8,land(a)-far); // 岸が近いほど低くなる
	h*=0.75+0.5*vnoise(vec3(cos(a)*3.0,sin(a)*3.0,age*0.4)); float c=cos(y*1.5708), q=(far+w*y)/rad; return vec3(cos(a)*sin(q),cos(q),sin(a)*sin(q))*(rad+h*c*c-1.0);
}
void vertex(){
	float a=UV.x*6.28319, y=UV.y; vec3 p=on(a,y); vec3 n=cross(on(a+0.02,y)-on(a-0.02,y),on(a,y+0.1)-on(a,y-0.1)); NORMAL=normalize(n*sign(dot(n,p)+1e-6)); VERTEX=p; lp=p; crest=cos(y*1.5708); fade=smoothstep(7.0,3.0,age); room=land(a)-big*(0.5+(0.28+0.05*age)*y)-reach*(1.0-exp(-age*0.55));
}
void fragment(){
	if(sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard; // 守りの円の中には描かない
	float n=vnoise(lp*0.05)*0.6+vnoise(lp*0.21-age)*0.4, foam=smoothstep(0.95,1.35,crest*0.85+n);
	ALBEDO=enc(mix(col*0.6,vec3(0.85),foam)); ROUGHNESS=mix(0.12,0.8,foam); ALPHA=fade*smoothstep(0.0,big*0.3,room)*smoothstep(0.0,0.45,crest)*smoothstep(big*0.5,big*1.6,length(VERTEX)); // 目の前を通るときに、画面を白く埋めない
}
