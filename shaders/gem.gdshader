shader_type spatial;
render_mode cull_back;
#include "fog.gdshaderinc"
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "gem.gdshaderinc"
#include "dent.gdshaderinc"
// 立っている水晶 (world/gem.gd)。COLOR: r 面ごとの乱数 / g 根もと 0 から先 1 / b 縁で 0、面のまん中で 1
global uniform float game_time; global uniform float wetness;
uniform float grain=1.0; // 内側の割れ目の細かさ (1mあたり)
varying vec3 p; varying vec3 at; varying float size; varying vec3 tint; varying float dip_;
void vertex(){
	vec3 o=MODEL_MATRIX[3].xyz; size=length(MODEL_MATRIX[1].xyz); p=VERTEX*size; at=normalize(o-dent_at); float k=fract(sin(dot(floor((o-dent_at)*0.5),vec3(12.9898,78.233,37.719)))*43758.5453);
	tint=gem_hue(at,grain>2.0?k*0.88:k); dip_=k; if(dent_n>0||trench_near(at,dent_R)) VERTEX+=dent_local(MODEL_MATRIX);
}
void fragment(){
	float dist=length(VERTEX); vec3 v=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.0)).xyz), n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz);
	float day=smoothstep(-0.1,0.3,dot(at,air_sun)); float id=COLOR.r; vec3 rf=refract(-v,n,0.67); float fine=smoothstep(90.0,20.0,dist*grain);
	vec3 q=(p+rf*(0.9/grain))*grain; vec3 sk=vec3(q.x+q.y*0.31,q.y*0.55+q.z*0.42,q.z-q.x*0.37); // 屈折した先の、傾いた内側の割れ目
	float i1=texture(facets,sk.xy*0.066+dip_).a, i2=texture(facets,sk.zx*0.17+dip_*7.0).a; float in_=mix(0.5,i1*0.65+i2*0.35,0.35+0.65*fine);
	vec3 hue=tint*(0.75+0.5*id); vec3 hot=gem_hot(tint,at,dip_);
	vec3 c=hue*(0.22+0.85*id*id)*(0.35+1.2*in_); c=mix(c,c*0.7+0.10*vec3(0.75,0.82,1.0),smoothstep(0.35,1.0,COLOR.g)*0.5); // 先へ行くほど澄む
	c*=0.86+0.22*smoothstep(0.2,0.8,abs(fract(p.y*1.7/max(size*0.4,0.6))-0.5)*2.0)*step(COLOR.g,0.86); // 柱面の横筋
	float nv=max(dot(n,v),0.0), f=0.07+0.80*pow(1.0-nv,4.0);
	vec3 e=gem_env(reflect(-v,n),1.0)*f*(0.3+0.9*id);
	float thru=pow(max(dot(-v,air_sun),0.0),3.0)*day; e+=tint*thru*(0.35+0.9*in_)*0.55*(1.0-0.5*abs(dot(n,air_sun))); // 日を背にした結晶は、中に光がにじむ
	e+=(tint+0.12)*step(0.90,i2)*pow(max(dot(reflect(-air_sun,normalize(n+vec3(i1,i2,id)-0.5)),v),0.0),10.0)*day*1.3*fine; // 奥の面のきらめき
	e+=tint*0.16*(0.3+in_)*(0.25+0.75*day)+hot*pow(1.0-COLOR.g,3.0)*(0.10+0.16*in_)*(0.6+0.4*sin(game_time*0.5+dip_*40.0)); // 根もとの奥にともる光
	float near=smoothstep(16.0,5.0,dist)*step(grain,0.5); if(near>0.0){ // 大きな柱と棚は、目の前では一色の板に見えるので、近くだけ中を見せる: 浅いひびと深いひび (視線に合わせてずれる)、白い曇り、育った層
		vec3 w1=p+rf*0.35, w2=p+rf*1.7; vec4 k1=texture(facets,vec2(w1.x+w1.y*0.31-w1.z*0.6,w1.y*0.85+w1.z*0.42)*0.055+dip_), k2=texture(facets,vec2(w2.z-w2.x*0.7+w2.y*0.2,w2.y*0.7-w2.x*0.35)*0.10+dip_*3.0);
		float m1=vnoise(vec3(w1.x+w1.y*0.55,w1.y*0.13-w1.x*0.10,w1.z-w1.y*0.35)*vec3(0.85,1.0,0.85)+dip_*5.0), m2=vnoise(vec3(w2.x-w2.y*0.5,w2.y*0.16+w2.z*0.12,w2.z)*vec3(0.62,1.0,0.62)+dip_*9.0); float mist=m2*0.65+m1*0.35, seam=abs(fract(p.y*0.62+mist*0.7)-0.5)*2.0;
		float turn=0.5+0.5*sin(dot(v,vec3(7.0,4.0,-6.0))+m2*9.0+k1.a*2.0); // 割れた面が、見る向きで光ったり消えたりする
		float o1=smoothstep(0.44,0.74,m2)*turn, o2=smoothstep(0.38,0.72,k1.a*0.5+k2.a*0.5); vec3 ln=normalize(cross(dFdx(p),dFdy(p))), lt=normalize(cross(vec3(0.02,1.0,0.03),ln)), lb=cross(ln,lt); // その面に沿った向き。ひびは、角で折れるまっすぐな線 (bump.gdshaderinc)
		float l1=fissure(vec2(dot(w1,lt),dot(w1,lb))+dip_*17.0)*o1, l2=fissure(vec2(dot(w2,lt),dot(w2,lb))*0.6+dip_*31.0)*o2; vec3 milk=mix(tint,vec3(0.62,0.66,0.74),0.55);
		vec3 c2=c*(0.45+1.1*k1.a)*(0.75+0.5*k2.a); c2=mix(c2,milk*0.55,smoothstep(0.42,0.75,mist)*0.75); c2=mix(c2,milk*0.7,smoothstep(0.80,1.0,seam)*0.38); c2*=1.0-0.25*l2; c2=mix(c2,milk*1.1,l1*0.45);
		c=mix(c,c2,near); e*=mix(1.0,0.30+1.4*mix(k1.a,mist,0.5),near); e+=near*(l1*(sky_col*0.22+tint*0.40)+l2*hot*0.035+tint*0.10*smoothstep(0.45,0.8,mist)); }
	vec3 px=dFdx(VERTEX), py=dFdy(VERTEX), dg=cross(py,NORMAL)*dFdx(COLOR.b)+cross(NORMAL,px)*dFdy(COLOR.b); // 縁へ向かう向き。角を細く面取りした面として、日か空を返す角だけを光らせる
	vec3 bev=normalize(n-normalize((INV_VIEW_MATRIX*vec4(dg*sign(dot(cross(px,py),NORMAL))+vec3(1e-9),0.0)).xyz)*0.75), br=reflect(-v,bev);
	e+=smoothstep(0.055/(1.0+size*0.03),0.0,COLOR.b)*smoothstep(160.0,30.0,dist*grain)*((tint+0.35)*pow(max(dot(br,air_sun),0.0),9.0)*day*1.6+sky_col*0.20*smoothstep(0.55,0.95,dot(br,sky_up)));
	float root=smoothstep(-0.15,grain>2.0?1.7:0.75,p.y*grain); c*=mix(0.30,1.0,root); e*=mix(0.45,1.0,root); // 根もとは、まわりの地面と小さな結晶の陰になる
	float far=smoothstep(90.0,320.0,dist)*step(grain,0.5)*day; if(far>0.0){ float lit=smoothstep(-0.15,0.65,dot(n,air_sun)), foot=smoothstep(0.0,0.45,COLOR.g); // 遠くの峰: 日の当たる面は空より明るく、陰の面と根もとは空より暗くして、輪郭を立てる
		c*=mix(1.0,mix(0.12,1.5,lit)*mix(0.25,1.0,foot),far); e*=mix(1.0,mix(0.15,1.1,lit)*mix(0.2,1.0,foot),far); }
	e+=hot*(1.0-day)*pow(1.0-COLOR.g,1.7)*(0.25+0.75*nv)*(0.14+1.5*in_*in_)*(0.75+0.25*sin(COLOR.g*7.0-game_time*0.45+dip_*40.0)); // 夜は、根もとから芯をつたって光がのぼり、先へ行くほど薄れる
	e+=tint*(1.0-day)*(0.03+0.24*id*id)*(0.35+0.65*max(dot(n,sky_up),0.0)); // 夜も、面の向きごとに明るさが違い、角が立つ
	ALBEDO=enc(c*(1.0-0.2*wetness)); EMISSION=enc(e); ROUGHNESS=mix(0.12,0.30,id); SPECULAR=0.6; vec4 air=haze(dist); air.a*=1.0-0.5*far; FOG=air;
}
