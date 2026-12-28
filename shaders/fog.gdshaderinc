#include "screen.gdshaderinc"
#include "air.gdshaderinc"
global uniform vec3 haze_col;
global uniform float haze_density;
global uniform float atmo_amount;
// 近景は距離フォグ、別の天体は空に透けて見える程度に抑える
vec4 haze(float dist){
	float a=1.0-exp(-dist*haze_density);
	float far=smoothstep(3500.0,7000.0,dist); // 地平線より先にあるのは別の天体
	a=mix(a,min(a,0.75*atmo_amount*clamp(max(haze_col.r,max(haze_col.g,haze_col.b))*1.2,0.0,1.0)),far); // 夜は空が光らないので、月はくっきり見える
	return vec4(enc(mix(haze_col,haze_col*haze_col*0.9,far)),a); // 別の天体は、地平線の白ではなく頭上の空の色に沈む。白いままだと昼の空でシャボン玉に見える
}
// 夜の側では足もとの星が日をさえぎるので光源を消している。空に見える別の天体には、その分の日なたを足す(n・sun はその天体の座標で)
global uniform float sun_block;
vec3 far_sun(vec3 albedo,vec3 n,vec3 sun,float dist){ return albedo*max(dot(n,sun),0.0)*0.6*sun_block*smoothstep(3500.0,7000.0,dist); }
