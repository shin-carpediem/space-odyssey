// 魔法でえぐれた地面の上げ下げ。world/planet.gd の dip() と同じ式。網も草木も元の高さのまま持ち、描くときにここで動かすので、見える地面と立つ高さは、どのコマでも同じになる
#include "trench.gdshaderinc"
uniform int dent_n=0; uniform vec4 dent[20]; uniform float dent_d[20]; // 向き (xyz) と半径 (w) / いまの深さ。長さは Planet.DENTS と一致させること
uniform float dent_R=1.0; uniform vec3 dent_at; // 星の半径と、世界の中での中心
vec4 dented(vec3 d){ // xyz: 傾き (高さ/距離)、w: 高さ
	vec4 o=vec4(0.0);
	for(int i=0;i<dent_n;i++){
		vec3 a=d-dent[i].xyz; float l=length(a); float q=l*dent_R/dent[i].w; if(q>=1.7) continue;
		float x=(q-1.08)/0.22; float g=0.24*exp(-x*x);
		o.w+=dent_d[i]*(g-max(0.0,1.0-q*q)); o.xyz+=a/max(l,1e-6)*dent_d[i]/dent[i].w*(g*-2.0*x/0.22+(q<1.0?2.0*q:0.0));
	}
	return trench_n>0?o+trenched(d,dent_R):o;
}
float charred(vec3 at){ // 世界の中の点 at が、どれだけ焼け跡に入っているか。穴ができる間に焦げ、埋まりきる間に消える (terrain.gdshader の焼け跡と同じ広がり)
	float o=0.0; vec3 d=normalize(at-dent_at); for(int i=0;i<dent_n;i++) o=max(o,smoothstep(1.6,0.85,distance(d,dent[i].xyz)*dent_R/dent[i].w)*smoothstep(0.0,0.05,dent_d[i]/dent[i].w)); return o;
}
float burnt_off(vec3 at){ // 穴の中ほどでは、草花は焼けて残らない。残る割合
	float o=1.0; vec3 d=normalize(at-dent_at); for(int i=0;i<dent_n;i++) o=min(o,mix(1.0,smoothstep(0.35,0.8,distance(d,dent[i].xyz)*dent_R/dent[i].w),smoothstep(0.0,0.05,dent_d[i]/dent[i].w))); return o;
}
vec3 dent_lift(vec3 at){ vec3 r=at-dent_at; float l=length(r); return (dent_n==0&&trench_n==0)||l<dent_R*0.5?vec3(0.0):r/l*dented(r/l).w; } // 世界の中の点 at に立つものが、地面と一緒に動く分
vec3 dent_local(mat4 m){ vec3 w=dent_lift(m[3].xyz); return vec3(dot(w,m[0].xyz)/dot(m[0].xyz,m[0].xyz),dot(w,m[1].xyz)/dot(m[1].xyz,m[1].xyz),dot(w,m[2].xyz)/dot(m[2].xyz,m[2].xyz)); } // それを、株の座標で
