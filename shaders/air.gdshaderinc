// 地球の空気の色。空 (sky) と昼空に透ける別の星 (fog) が同じ式を使うので、遠くの山は背後の空へそのまま溶ける。世界に夜はないので、いつも昼の色
global uniform vec3 sky_up; global uniform vec3 air_col; global uniform vec3 air_sun; global uniform float earthly; // earthly: 地球の空の下なら1
vec3 earth_air(vec3 d){
	float s=dot(d,air_sun), h=clamp(dot(d,sky_up),0.0,1.0); float hz=pow(1.0-h,3.0);
	return mix(air_col*air_col*0.4,mix(air_col,vec3(0.8),0.3)*0.7,hz)+vec3(1.0,0.9,0.7)*pow(max(s,0.0),60.0)*0.35; // 日のまわりのまぶしさ
}
// 洞窟と石室の奥では、画面全体の彩度を落として、暗さに慣れた目の見え方にしている (heavens.gd)。入口からのぞく空は、その分を先に足しておき、色を残す
global uniform float sky_vivid;
vec3 vivid(vec3 c){ float g=dot(c,vec3(0.3333)); return max(vec3(g)+(c-g)*sky_vivid,vec3(0.0)); }
