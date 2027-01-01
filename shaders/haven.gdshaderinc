// 守りの円の内側か。技の見た目 (刃、光の矢、裂け目、岩、根…) は、ここで切れて、街の中には描かれない。値は magic/haven.gd が毎コマ渡す
global uniform vec4 haven_a0; global uniform vec4 haven_b0; global uniform vec4 haven_a1; global uniform vec4 haven_b1; // a: 星の中心 (世界) と、敷地の地面までの距離 / b: 街の真上の向き×円の頂の高さ と、星の半径を1とした敷地の広さ (0 なら無い)
const float SWELL=2.5; // 膜のふくらみ。world/city.gd の _swell と一致させること
global uniform vec4 haven_c0; global uniform sampler2D haven_e0; global uniform vec4 haven_c1; global uniform sampler2D haven_e1; // 起伏に沿う街: 街の東の向きと、起伏があるか / 縁の地面の高さの表 (行は、縁の内・縁・外)
const float HEM=4.0; const float LIP=10.0; // world/town.gd と一致させること
float brim_at(sampler2D t,float u,int row){ // 東から南へ u 周 (0〜1) まわった所の、縁の高さ
	int n=textureSize(t,0).x; float x=fract(u)*float(n); int i=int(x); return mix(texelFetch(t,ivec2(i%n,row),0).r,texelFetch(t,ivec2((i+1)%n,row),0).r,x-float(i));
}
float swell(float q){ return pow(max(1.0-pow(q,SWELL),0.0),1.0/SWELL); }
bool under(vec3 at,vec4 a,vec4 b,vec4 c,sampler2D t){
	if(b.w<=0.0) return false;
	vec3 v=at-a.xyz; float l=length(v), high=length(b.xyz); float s=distance(v/l,b.xyz/high)/b.w;
	if(s>=1.0) return false;
	float sill=0.0; if(c.w>0.5) sill=brim_at(t,atan(dot(v,cross(c.xyz,b.xyz/high)),dot(v,c.xyz))/6.2831853,1)*pow(s,HEM);
	return l-a.w-sill<high*swell(s);
}
bool sheltered(vec3 at){ return under(at,haven_a0,haven_b0,haven_c0,haven_e0)||under(at,haven_a1,haven_b1,haven_c1,haven_e1); }
