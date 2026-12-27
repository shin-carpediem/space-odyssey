shader_type spatial;
render_mode fog_disabled;   // 遠くても霞で白ませない。黒い岩として見せる
#include "noise.gdshaderinc"
#include "screen.gdshaderinc"
// 隕石。黒く焼けた溶融皮殻に、親指で押したようなくぼみ。割れ目と、落ちていく側の面が赤熱する
uniform vec3 fall=vec3(0.0,-1.0,0.0);   // 落ちていく向き(ワールド)
varying vec3 p; varying vec3 wn;
void vertex(){ p=VERTEX; wn=MODEL_NORMAL_MATRIX*NORMAL; }
void fragment(){
	float pits=smoothstep(0.35,0.6,vnoise(p*7.0));
	float crack=smoothstep(0.022,0.0,abs(fbm(p*3.0)-0.5));
	float front=smoothstep(-0.1,0.9,dot(normalize(wn),fall));
	ALBEDO=mix(vec3(0.03,0.026,0.024),vec3(0.1,0.075,0.055),pits*0.6+fbm(p*20.0)*0.4);
	ROUGHNESS=mix(0.5,0.95,pits);
	float heat=front*smoothstep(0.52,0.82,fbm(p*2.5+7.0));   // 赤熱はまだら。黒い皮殻が見えるように
	EMISSION=vec3(1.0,0.24,0.035)*(crack*(0.3+front*1.0)+heat*0.6)+vec3(1.0,0.6,0.25)*pow(heat,3.0)*0.8;
	ALBEDO=enc(ALBEDO); EMISSION=enc(EMISSION);
}
