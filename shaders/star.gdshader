shader_type spatial;
render_mode unshaded,fog_disabled;
#include "screen.gdshaderinc"
global uniform float game_time; global uniform float atmo_amount;
#include "noise.gdshaderinc"
uniform vec3 col;
varying vec3 p;
void vertex(){ p=normalize(VERTEX); VERTEX*=1.0-0.5*atmo_amount; } // 大気の底から見る日輪は小さく締まる
void fragment(){
	float n=fbm(p*9.0+fbm(p*20.0+game_time*0.05)*1.5+game_time*0.02);
	float f=dot(NORMAL,VIEW);
	ALBEDO=mix(col*1.5,vec3(5.0),smoothstep(0.35,0.7,n)*0.35)*(0.6+f)*2.0;
	ALBEDO=enc(ALBEDO);
}
