// 守りの円の内側か。技の見た目 (刃、光条、裂け目、岩、根…) は、ここで切れて、街の中には描かれない。値は magic/haven.gd が毎コマ渡す
global uniform vec4 haven_a0; global uniform vec4 haven_b0; global uniform vec4 haven_a1; global uniform vec4 haven_b1; // a: 星の中心 (世界) と、敷地の地面までの距離 / b: 街の真上の向き×円の頂の高さ と、星の半径を1とした敷地の広さ (0 なら無い)
const float SWELL=2.5; // 膜のふくらみ。world/city.gd の _swell と一致させること
float swell(float q){ return pow(max(1.0-pow(q,SWELL),0.0),1.0/SWELL); }
bool under(vec3 at,vec4 a,vec4 b){
	if(b.w<=0.0) return false;
	vec3 v=at-a.xyz; float l=length(v), high=length(b.xyz); float s=distance(v/l,b.xyz/high)/b.w;
	return s<1.0&&l-a.w<high*swell(s);
}
bool sheltered(vec3 at){ return under(at,haven_a0,haven_b0)||under(at,haven_a1,haven_b1); }
