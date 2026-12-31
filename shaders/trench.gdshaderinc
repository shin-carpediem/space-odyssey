// 一直線にえぐれた溝の上げ下げ。world/trench.gd と同じ式。dent.gdshaderinc (丸い穴) から呼ばれる
uniform int trench_n=0; uniform vec4 trench_a[8]; uniform vec4 trench_b[8]; // 始点の向き (xyz) と半幅 (w) / いま届いている端の向き (xyz) と、いまの深さ (w)。長さは Trench.SHOWN と一致させること
uniform vec4 trench_c[8]; // 溝を通る大きな円の面の向き (xyz) と、その面から何 m 離れれば何も起きないか の二乗 (w)
uniform float trench_hot[8]; // 刻まれた時の熱の残り。1 から 0 へ冷める
bool trench_near(vec3 r,float rad){ // 星の中心から r の所 (長さは問わない) が、どれかの溝の帯にかかるか。景色の頂点のほとんどは外れるので、重い計算の前に、掛け算だけで見分ける
	float l=dot(r,r); for(int i=0;i<trench_n;i++){ float s=dot(r,trench_c[i].xyz)*rad; if(s*s<trench_c[i].w*l) return true; } return false;
}
float trench_q(int i,vec3 d,float rad,out vec3 off,out float wide){ // 芯からの隔たりが、その場所の半幅の何倍か
	vec3 a=trench_a[i].xyz, ab=trench_b[i].xyz-a; vec3 c=normalize(a+ab*clamp(dot(d-a,ab)/max(dot(ab,ab),1e-12),0.0,1.0));
	off=d-c; float l=length(off)*rad/trench_a[i].w; wide=trench_a[i].w; if(l>2.2) return l; // 溝から遠い所では、幅の揺らぎは要らない (幅は1.19倍までで、1.85より外には何も起きない)
	float s=distance(a,c)*rad/trench_a[i].w; wide=trench_a[i].w*(1.0+0.12*sin(s*1.7)+0.07*sin(s*4.3+1.0)); return length(off)*rad/wide;
}
void shore(float up,vec3 lie,inout float high,inout vec3 lean){ // 縁は、海の中では盛り上がらない。丸い穴も溝も同じ。up はえぐれる前の地面の、海面からの高さ。20 は Planet.SHORE、0.3 は 6/20
	if(high>0.0){ float y=clamp(up/20.0,0.0,1.0), k=y*y*(3.0-2.0*y); lean=lean*k+high*0.3*y*(1.0-y)*lie; high*=k; }
}
vec4 trenched(vec3 d,float rad,float up,vec3 lie){ // xyz: 傾き、w: 高さ
	vec4 o=vec4(0.0);
	for(int i=0;i<trench_n;i++){
		vec3 a; float w; float q=trench_q(i,d,rad,a,w); if(q>=1.7) continue;
		float x=(q-1.08)/0.22; float g=0.24*exp(-x*x); float deep=trench_b[i].w;
		float high=deep*(g-max(0.0,1.0-q*q)); vec3 lean=a/max(length(a),1e-6)*deep/w*(g*-2.0*x/0.22+(q<1.0?2.0*q:0.0));
		shore(up,lie,high,lean); o.w+=high; o.xyz+=lean;
	}
	return o;
}
float trench_burn(vec3 d,float rad,float edge,out float hot,out vec2 cut){ // 焼けて剝き出しになった度合い。edge は縁の乱れ。hot は、底に残る赤い熱。cut は、いちばん近い芯からの隔たり (半幅の何倍か) と、その溝の深さ
	float o=0.0; hot=0.0; cut=vec2(9.0,0.0); vec3 a; float w; for(int i=0;i<trench_n;i++){ float q=trench_q(i,d,rad,a,w); if(q<cut.x) cut=vec2(q,trench_b[i].w); q+=edge; float k=smoothstep(0.0,0.05,trench_b[i].w/trench_a[i].w); o=max(o,smoothstep(1.6,0.85,q)*k); hot=max(hot,trench_hot[i]*k*smoothstep(1.0,0.2,q)); } return o;
}
float trench_stand(vec3 d,float rad,float up,out vec2 mark){ // 草木の一株が、上下に動く高さ。mark は、焼けた度合い (x) と、残る割合 (y)。溝の中ほどでは、草花は残らない。頂点の数だけ呼ばれるので、一度に求め、傾きは求めない
	float o=0.0; mark=vec2(0.0,1.0); vec3 a; float w;
	for(int i=0;i<trench_n;i++){
		float q=trench_q(i,d,rad,a,w); if(q>=1.7) continue;
		float x=(q-1.08)/0.22, high=trench_b[i].w*(0.24*exp(-x*x)-max(0.0,1.0-q*q)); vec3 none=vec3(0.0); shore(up,none,high,none); o+=high;
		float k=smoothstep(0.0,0.05,trench_b[i].w/trench_a[i].w); mark=vec2(max(mark.x,smoothstep(1.6,0.85,q)*k),min(mark.y,mix(1.0,smoothstep(0.35,0.8,q),k)));
	}
	return o;
}
