// 魔法でえぐれた地面の上げ下げ。world/planet.gd の dip() と同じ式。網も草木も元の高さのまま持ち、描くときにここで動かすので、見える地面と立つ高さは、どのコマでも同じになる
#include "trench.gdshaderinc"
uniform int dent_n=0; uniform vec4 dent[20]; uniform float dent_d[20]; // 向き (xyz) と半径 (w) / いまの深さ。長さは Planet.DENTS と一致させること
uniform float dent_sea=-1e9; uniform float dent_R=1.0; uniform vec3 dent_at; // 海面の高さ (なければ、ずっと下) / 星の半径と、世界の中での中心
uniform int held_n=0; uniform vec4 held[24]; uniform int dent_k[20]; // 守られていた街 (中心の向きと敷地の広さ) / 穴ごとの、及ばなかった街 (held の番号の桁)
vec4 bank(int i,vec3 d){ // 穴 i が、守られた街の縁で止まる分。xyz: 傾き、w: 残る割合。world/city.gd の bank と同じ式
	vec4 o=vec4(0.0,0.0,0.0,1.0);
	for(int j=0;j<held_n;j++){
		if((dent_k[i]&(1<<j))==0) continue;
		vec3 a=d-held[j].xyz; float l=length(a), wide=max(12.0,dent[i].w*0.2); float x=clamp((l*dent_R-held[j].w-4.0)/wide,0.0,1.0); float k=x*x*(3.0-2.0*x);
		o.xyz=o.xyz*k+a/max(l,1e-6)*(6.0*x*(1.0-x)/wide)*o.w; o.w*=k;
	}
	return o;
}
bool spared(int mask,vec3 d){ // 焼け跡も、守られた街の縁で止まる
	for(int j=0;j<held_n;j++) if((mask&(1<<j))!=0&&distance(d,held[j].xyz)*dent_R<held[j].w) return true;
	return false;
}
vec4 holes(vec3 d,float bare,vec3 lie){ // 丸い穴だけの分。 xyz: 傾き (高さ/距離)、w: 高さ。bare と lie は、えぐれる前の地面の高さと傾き
	vec4 o=vec4(0.0);
	for(int i=0;i<dent_n;i++){
		vec3 a=d-dent[i].xyz; float l=length(a); float q=l*dent_R/dent[i].w; if(q>=1.7) continue;
		float x=(q-1.08)/0.22; float g=0.24*exp(-x*x);
		float high=dent_d[i]*(g-max(0.0,1.0-q*q)); vec3 lean=a/max(l,1e-6)*dent_d[i]/dent[i].w*(g*-2.0*x/0.22+(q<1.0?2.0*q:0.0));
		shore(bare-dent_sea,lie,high,lean);
		if(dent_k[i]!=0){ vec4 b=bank(i,d); lean=lean*b.w+high*b.xyz; high*=b.w; }
		o.w+=high; o.xyz+=lean;
	}
	return o;
}
vec4 dented(vec3 d,float bare,vec3 lie){ vec4 o=holes(d,bare,lie); return trench_n>0?o+trenched(d,dent_R,bare-dent_sea,lie):o; } // 溝も合わせた分
float charred(vec3 at){ // 世界の中の点 at が、どれだけ焼け跡に入っているか。穴ができる間に焦げ、埋まりきる間に消える (terrain.gdshader の焼け跡と同じ広がり)
	float o=0.0; vec3 d=normalize(at-dent_at); for(int i=0;i<dent_n;i++) if(dent_k[i]==0||!spared(dent_k[i],d)) o=max(o,smoothstep(1.6,0.85,distance(d,dent[i].xyz)*dent_R/dent[i].w)*smoothstep(0.0,0.05,dent_d[i]/dent[i].w)); return o;
}
float burnt_off(vec3 at){ // 穴の中ほどでは、草花は焼けて残らない。残る割合
	float o=1.0; vec3 d=normalize(at-dent_at); for(int i=0;i<dent_n;i++) if(dent_k[i]==0||!spared(dent_k[i],d)) o=min(o,mix(1.0,smoothstep(0.35,0.8,distance(d,dent[i].xyz)*dent_R/dent[i].w),smoothstep(0.0,0.05,dent_d[i]/dent[i].w))); return o;
}
vec3 dent_lift(vec3 at){ vec3 r=at-dent_at; float l=length(r); return (dent_n==0&&trench_n==0)||l<dent_R*0.5?vec3(0.0):r/l*dented(r/l,l-dent_R,vec3(0.0)).w; } // 世界の中の点 at に立つものが、地面と一緒に動く分
vec3 dent_mid(vec3 at){ vec3 r=at-dent_at; float l=length(r); return dent_n==0||l<dent_R*0.5?vec3(0.0):r/l*holes(r/l,l-dent_R,vec3(0.0)).w; } // 草木の集まりの中心が動く分。溝は浅いので数えない (world/planet.gd の _follow と同じ中心にする)
vec3 dent_in(mat4 m,vec3 w){ return vec3(dot(w,m[0].xyz)/dot(m[0].xyz,m[0].xyz),dot(w,m[1].xyz)/dot(m[1].xyz,m[1].xyz),dot(w,m[2].xyz)/dot(m[2].xyz,m[2].xyz)); } // 世界の中での動きを、株の座標で
vec3 dent_local(mat4 m){ return dent_in(m,dent_lift(m[3].xyz)); }
vec3 dent_stand(mat4 m,out vec2 cut){ // dent_local と同じ動きと、溝に焼かれた度合い (trench_stand の mark) を、一度に
	vec3 r=m[3].xyz-dent_at; float l=length(r); cut=vec2(0.0,1.0); if(l<dent_R*0.5) return vec3(0.0);
	vec3 d=r/l; return dent_in(m,d*(holes(d,l-dent_R,vec3(0.0)).w+trench_stand(d,dent_R,l-dent_R-dent_sea,cut)));
}
