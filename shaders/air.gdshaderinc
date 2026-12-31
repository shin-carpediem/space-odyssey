// 地球の空気の色。空 (sky)・谷の靄と遠景 (mist)・昼空に透ける別の星 (fog) が同じ式を使うので、遠くの山は背後の空へそのまま溶ける
global uniform vec3 sky_up; global uniform vec3 air_col; global uniform vec3 air_sun; global uniform vec4 air_moon; global uniform float earthly; // air_moon: 夜を照らす星の向きと強さ。earthly: 地球の空の下なら1
vec3 earth_air(vec3 d){
	float e=dot(sky_up,air_sun), s=dot(d,air_sun); float h=clamp(dot(d,sky_up),0.0,1.0); float hz=pow(1.0-h,3.0); float day=smoothstep(-0.2,0.25,e);
	vec3 noon=mix(air_col*air_col*0.4,mix(air_col,vec3(0.8),0.3)*0.7,hz)*day;
	float side=0.5+0.5*s; // 日の側1、反対側0
	vec3 dusk=mix(vec3(0.035,0.075,0.175),vec3(0.135,0.185,0.29),exp(-h*2.4));
	dusk+=vec3(0.50,0.15,0.11)*pow(side,5.0)*exp(-h*2.6)+vec3(0.050,0.020,0.0)*exp(-h*4.0); // 日の側は、地平の橙から薄紅をへて頭上の青へ。反対側にも、ほのかな暖かさ
	dusk=mix(dusk,mix(vec3(0.21,0.195,0.25),vec3(0.86,0.44,0.21),side*side*side),exp(-h*7.0)*0.85); // 地平に残る光。日の反対側は、地球の影の青灰色
	dusk+=vec3(0.115,0.045,0.040)*exp(-pow((h-0.17)/0.09,2.0))*(1.0-side); // その影の上に、淡い紅の帯
	dusk+=vec3(1.0,0.52,0.24)*pow(max(s,0.0),24.0)*0.30;
	vec3 air=mix(noon,dusk*smoothstep(-0.32,0.08,e),smoothstep(0.42,0.04,e)*0.9);
	air+=vec3(1.0,0.9,0.7)*pow(max(s,0.0),60.0)*day*0.35; // 日のまわりのまぶしさ
	float m=max(dot(d,air_moon.xyz),0.0); // 夜: 天頂は黒に近い藍、地平だけわずかに明るい。月のまわりに淡い光
	return air+smoothstep(0.05,-0.25,e)*(mix(vec3(0.0021,0.0026,0.0088),vec3(0.0062,0.0088,0.0215),hz*hz)+vec3(0.45,0.60,0.95)*air_moon.w*(0.011*pow(m,220.0)+0.004*pow(m,24.0)+0.002*m));
}
float starlit(vec3 air){ return smoothstep(0.055,0.014,dot(air,vec3(0.2,0.7,0.1))); } // 明るい空では星は見えない。暮れると、先に暗くなる天頂から現れる
// 夜は画面全体の彩度を落として、月明かりの下の地面の色を沈めている (heavens.gd)。空にあるものは、その分を先に足しておき、色を残す
global uniform float sky_vivid;
vec3 vivid(vec3 c){ float g=dot(c,vec3(0.3333)); return max(vec3(g)+(c-g)*sky_vivid,vec3(0.0)); }
