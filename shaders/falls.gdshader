shader_type spatial;
render_mode cull_disabled;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
// 落ちる水。一枚の幕ではなく、幾筋にも分かれて落ち、筋が下へ流れ続ける。足もとは水煙で白くけむる
varying vec3 p;
void vertex(){ p=VERTEX; }
void fragment(){
	float a=atan(p.x,p.z)*94.0; // 崖に沿った横の位置 (m)
	float gap=vnoise(vec3(a*0.16,p.y*0.012,3.0))+0.25*vnoise(vec3(a*0.9,p.y*0.05,7.0)); // 水のない岩肌
	if(gap<0.52-0.2*smoothstep(25.0,0.0,p.y)) discard; // 下ほど広がってつながる
	float run=fbm(vec3(a*0.7,(p.y+TIME*16.0)*0.09,1.0)); float fine=vnoise(vec3(a*3.0,(p.y+TIME*22.0)*0.3,5.0));
	vec3 c=mix(vec3(0.3,0.45,0.52),vec3(0.8,0.86,0.88),smoothstep(0.3,0.7,run*0.7+fine*0.3));
	c=mix(c,vec3(0.85,0.88,0.9),smoothstep(22.0,2.0,p.y)); // 水煙
	ALBEDO=enc(c); ROUGHNESS=0.35; SPECULAR=0.4;
}
