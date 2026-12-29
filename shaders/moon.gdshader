shader_type spatial;
render_mode unshaded;
// 空に浮かぶ砕けた月とかけら (world/shattered.gd)。昼は空の色に沈み、夜は日を受けて明るい。COLOR.r: 割れ口
#include "noise.gdshaderinc"
#include "fog.gdshaderinc"
uniform vec3 sun; uniform vec3 crust; uniform vec3 core;
varying vec3 p; varying vec3 n; varying float cut;
void vertex(){ p=VERTEX+MODEL_MATRIX[3].xyz*0.00013; n=normalize(mat3(MODEL_MATRIX)*NORMAL); cut=COLOR.r; }
void fragment(){
	float a=fbm(p*3.1), b=fbm(p*9.0+4.0); float pit=smoothstep(0.50,0.62,vnoise(p*5.3+9.0))*0.35;
	vec3 c=mix(crust*(0.55+0.75*a)*(1.0-pit),core*(0.45+0.9*b),cut); float day=max(dot(normalize(n+(vec3(a,b,a*b*2.0)-0.5)*0.35),sun),0.0);
	ALBEDO=enc(c*(0.012+day*0.85)); FOG=haze(length(VERTEX));
}
