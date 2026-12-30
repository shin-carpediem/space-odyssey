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
	vec3 d=vec3(cos(a),sin(a),0.0); h*=0.3+0.5*vnoise(d*3.0+vec3(0.0,0.0,age*0.4))+0.45*vnoise(d*9.0+vec3(3.0,0.0,age*0.7))+0.3*vnoise(d*19.0-vec3(0.0,5.0,age)); // 波がしらの高さは、ところどころで違う
	float c=cos(y*1.5708), q=(far+w*y)/rad; return vec3(cos(a)*sin(q),cos(q),sin(a)*sin(q))*(rad+h*c*c-1.0);
}
void vertex(){
	float a=UV.x*6.28319, y=UV.y; vec3 p=on(a,y); vec3 n=cross(on(a+0.02,y)-on(a-0.02,y),on(a,y+0.1)-on(a,y-0.1)); NORMAL=normalize(n*sign(dot(n,p)+1e-6)); VERTEX=p; lp=p; crest=cos(y*1.5708); fade=smoothstep(7.0,3.0,age); room=land(a)-big*(0.5+(0.28+0.05*age)*y)-reach*(1.0-exp(-age*0.55));
}
void fragment(){
	if(sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard; // 守りの円の中には描かない
	vec3 up=normalize((VIEW_MATRIX*MODEL_MATRIX*vec4(normalize(lp),0.0)).xyz); NORMAL=normalize(NORMAL+up*0.7); // 日の当たらない側も、岩の影のように黒く沈ませない
	float n=vnoise(lp*0.05)*0.45+vnoise(lp*0.21-age)*0.35+vnoise(lp*0.7+age)*0.2, foam=smoothstep(0.98,1.32,crest*0.72+n); // 泡は波がしらに寄る
	vec3 water=col*1.3+vec3(0.0,0.05,0.045)+vec3(0.02,0.15,0.14)*crest*crest; // 薄く立った水ほど、光が抜けて青緑に見える
	ALBEDO=enc(mix(water,vec3(0.8,0.89,0.92),foam)); ROUGHNESS=mix(0.2,0.9,foam); SPECULAR=mix(0.5,0.1,foam); BACKLIGHT=mix(vec3(0.05,0.2,0.2),vec3(0.3),foam);
	float side=1.0-abs(dot(up,VIEW)), top=smoothstep(0.25,0.98,crest)*side*side*(1.2+(0.5-n)*1.2); // 横から見ると、上へ行くほどちぎれて薄くなり、波がしらの線は空に消える
	ALPHA=fade*smoothstep(0.0,big*0.3,room)*smoothstep(0.0,0.45,crest)*(1.0-clamp(top,0.0,1.0))*smoothstep(big*0.5,big*1.6,length(VERTEX)); // 目の前を通るときに、画面を白く埋めない
}
