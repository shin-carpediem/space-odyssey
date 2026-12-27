#include "screen.gdshaderinc"
global uniform vec3 haze_col;
global uniform float haze_density;
global uniform float atmo_amount;
// 近景は距離フォグ、別の天体は空に透けて見える程度に抑える
vec4 haze(float dist){
	float a=1.0-exp(-dist*haze_density);
	a=mix(a,min(a,0.6*atmo_amount),smoothstep(3500.0,7000.0,dist)); // 地平線より先にあるのは別の天体
	return vec4(enc(haze_col),a);
}
