shader_type spatial;
render_mode cull_disabled;
// 押し寄せる水の壁。濃い水の色の上に、波頭と筋の白い泡。光らせず、日に照らされる
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
varying vec3 wp;
void vertex(){
	vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	float crest=smoothstep(0.35,1.0,VERTEX.y);
	VERTEX.y*=1.0+0.1*crest*(vnoise(vec3(w.x*0.05,TIME*1.3,w.z*0.05))-0.5)*2.0; // 波頭は不ぞろいにうねる
	VERTEX.y*=smoothstep(1.0,0.9,abs(VERTEX.x)); // 両端だけ低くなって地に消える
	wp=w;
}
void fragment(){
	vec3 q=wp*0.12; float t=TIME;
	float n=fbm(vec3(q.x,q.y*2.5-t*2.2,q.z));
	float back=smoothstep(0.32,0.0,UV.y), top=smoothstep(0.2,0.34,UV.y)*smoothstep(0.52,0.4,UV.y), face=smoothstep(0.45,0.6,UV.y);
	float lines=smoothstep(0.5,0.75,vnoise(vec3(q.x*1.2,UV.y*46.0+t*2.0,3.0))+(n-0.5)*0.6); // 背には、波と平行な泡の筋
	float fall=smoothstep(0.55,0.8,vnoise(vec3(q.x*7.0,UV.y*5.0-t*3.5,q.z*7.0))); // 前の面には、流れ落ちる筋
	float foam=clamp(top*smoothstep(0.25,0.5,n+top*0.4)*1.2+back*lines*0.7+face*fall*0.6+smoothstep(0.9,1.0,UV.y)+smoothstep(0.06,0.0,UV.y),0.0,1.0);
	vec3 deep=mix(vec3(0.012,0.07,0.09),vec3(0.03,0.15,0.17),smoothstep(0.0,0.4,UV.y)+(n-0.5)*0.5);
	ALBEDO=enc(mix(deep,vec3(0.6,0.66,0.68),foam));
	ROUGHNESS=mix(0.3,0.9,foam); SPECULAR=0.4;
	NORMAL=bump(NORMAL,VERTEX,(n*0.5+lines*back*0.2)*smoothstep(300.0,20.0,length(VERTEX)));
}
