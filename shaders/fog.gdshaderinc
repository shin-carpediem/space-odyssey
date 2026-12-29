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
// 地球の空に見える別の天体 (dir: 視線の向き)。空気の光は天体の手前にあるので、陰の側は空の色そのものになり、日の当たる側だけが淡く浮く
vec4 haze_to(float dist,vec3 dir){
	vec4 f=haze(dist); float far=smoothstep(3500.0,7000.0,dist)*earthly*atmo_amount; if(far<=0.0) return f;
	vec3 air=earth_air(dir); float lum=max(air.r,max(air.g,air.b)); float a=clamp(lum*3.0,0.0,0.84)+0.10*smoothstep(0.35,0.6,lum); // 地平に近い明るい空ほど、星は淡い
	return mix(f,vec4(air/max(a,0.3),a),far); // 物の側の霧は、描画のあとで画面の色に直される。空の色に合わせるときは enc を通さない
}
// 地上から見上げる惑星の、日の当たる側の色: 昼は空の光に負けない白さまで上げ、朝夕は夕空の淡い桃色に染まる
vec3 aloft(){ float e=dot(sky_up,air_sun); return mix(vec3(1.0),mix(mix(vec3(1.0),vec3(1.18,1.0,0.95),smoothstep(-0.25,-0.02,e)),vec3(1.95),smoothstep(0.1,0.5,e)),earthly*atmo_amount); }
// 夜の側では足もとの星が日をさえぎるので光源を消している。空に見える別の天体には、その分の日なたを足す。明るすぎると、葉のすき間からのぞいた時に白く光る葉に見える(n・sun はその天体の座標で)
global uniform float sun_block;
vec3 far_sun(vec3 albedo,vec3 n,vec3 sun,float dist){ return vivid(albedo)*max(dot(n,sun),0.0)*0.2*sun_block*smoothstep(3500.0,7000.0,dist); }
