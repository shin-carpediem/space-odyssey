shader_type spatial;
render_mode cull_back;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
// 熱水泉。まん中は深い青の湯、縁へ向かって緑・黄・橙の微生物の帯、その外は白く乾いた湯の華。帯は流れ出す筋に沿って乱れる
varying vec3 p;
void vertex(){ p=VERTEX; }
void fragment(){
	float a=atan(p.z,p.x); float f=fbm(p*0.07), ff=fbm(p*0.6);
	float run=fbm(vec3(cos(a),sin(a),0.0)*5.0+length(p.xz)*0.012); // 外へ流れ出す筋
	float d=length(p.xz)/45.0+(f-0.5)*0.42+(run-0.5)*0.5*smoothstep(0.3,1.0,length(p.xz)/45.0);
	vec3 c=vec3(0.005,0.05,0.22); // 深み
	c=mix(c,vec3(0.02,0.3,0.42),smoothstep(0.25,0.5,d));
	c=mix(c,vec3(0.1,0.34,0.12),smoothstep(0.52,0.62,d));
	c=mix(c,vec3(0.55,0.38,0.04),smoothstep(0.62,0.74,d));
	c=mix(c,vec3(0.42,0.1,0.015),smoothstep(0.74,0.9,d));
	c=mix(c,vec3(0.16,0.07,0.03),smoothstep(0.9,1.02,d)); // 湯に濡れた茶色の縁
	float dry=smoothstep(1.0,1.22,d);
	c=mix(c,vec3(0.36,0.33,0.27)*(0.6+0.7*ff),dry); // 乾いた湯の華
	float wet=1.0-smoothstep(0.55,1.05,d);
	ALBEDO=enc(c*(0.85+0.3*ff)); ROUGHNESS=mix(0.9,0.08,wet); SPECULAR=mix(0.3,0.6,wet);
	NORMAL=bump(NORMAL,VERTEX,(ff*0.05+fbm(p*2.5)*0.02)*(1.0-wet));
}
