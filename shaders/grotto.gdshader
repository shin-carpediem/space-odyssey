shader_type spatial;
render_mode unshaded, cull_back;
#include "grotto.gdshaderinc"
#include "bump.gdshaderinc"
#include "ice.gdshaderinc"
// 通路と大空洞の、壁と床。UV: x 入口からの道のり (m) / y 氷 0 から水晶 1 へ変わった度合い (1.5 は、床の割れ目の横腹)。COLOR: 焼いた明かり (平方根)
uniform vec4 posts[12]; // 大きな柱 [x, z, 太さ, 石の色]。磨かれた床に映る
uniform vec4 bolts[2]; // 飛んでいる光の輪 [所, 光っていれば 1] (life/hoops.gd)
uniform vec4 marks[7]; uniform int marked=0; // 輪の攻めが当たる床の円 [x, z, 半径, 満ちた割合] (life/hoops.gd)
varying vec3 p; varying vec3 eye;
void vertex(){ p=VERTEX; eye=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.0)).xyz; }
// 氷の中の、曇りと凍り直した層
float cloud(vec3 q){ float a=vnoise(q*vec3(0.55,1.7,0.55)+3.0), b=vnoise(q*vec3(1.6,4.6,1.6)+a*3.0); return a*0.6+b*0.4; }
void fragment(){
	vec2 u=fresh_cut?vec2(gate+30.0,0.95):UV; float dist=length(VERTEX), s=u.x, ring=wave(p,s)*mix(0.35,1.0,smoothstep(0.1,0.8,u.y)), lit=gain*(1.0+1.6*ring); vec3 v=(p-eye)/max(dist,0.001), L=(fresh_cut?vec3(0.10,0.34,0.46)*COLOR.r*COLOR.r*1.6:COLOR.rgb*COLOR.rgb*2.0)*lit+vec3(0.03,0.16,0.24)*ring*smoothstep(0.0,0.9,u.y), day=day_in(s); mat3 home=mat3(inverse(MODEL_MATRIX))*mat3(INV_VIEW_MATRIX);
	vec3 n=normalize(home*NORMAL), dx=dFdx(p), dy=dFdy(p), flat_=normalize(cross(dy,dx)); if(dot(flat_,v)>0.0) flat_=-flat_;
	float k=smoothstep(0.30,0.62,min(u.y,1.0)+(vnoise(p*0.45)-0.5)*0.55*step(0.02,u.y)*step(u.y,0.98)); vec3 o=vec3(0.0);
	if(k<0.999){ // 氷: 掌ほどに波打って融けた面、欠けた角、中を通る割れ目と層、閉じこめられた気泡、濡れたつや
		float px=length(fwidth(p))*0.5, near=smoothstep(16.0,2.0,dist)*smoothstep(0.030,0.006,px), mid=smoothstep(0.14,0.02,px); vec3 w=pow(abs(n),vec3(6.0)); w/=w.x+w.y+w.z; const float wide=0.075; float kb=blur(dx*wide,dy*wide), ks=blur(dx*0.31,dy*0.31);
		vec3 b3=chip(p*wide,w,dx*wide*kb,dy*wide*kb), s3=chip(p*0.31+0.3,w,dx*0.31*ks,dy*0.31*ks); b3.yz/=kb; s3.yz/=ks;
		float dent=vnoise(p*vec3(1.5,2.1,1.5)), fine=vnoise(p*vec3(5.0,7.0,5.0)+dent*2.0), ridge=dent*2.0-1.0, h=-sqrt(ridge*ridge+0.05)*0.34*mid+fine*0.022*near; vec3 nn=tilt(NORMAL,VERTEX,(b3.yz*0.22+s3.yz*0.08)*mid+vec2(dFdx(h),dFdy(h))), N=normalize(home*nn);
		float nv=max(dot(N,-v),0.0); vec3 rf=refract(v,N,0.76), q1=p+rf*0.25, q2=p+rf*1.1;
		float c1=cloud(q1), c2=cloud(q2*0.8+5.0), hole=vnoise(p*vec3(0.5,0.22,0.5)+9.0);
		float line=0.0, below=0.0; if(dist<30.0){ line=max(sheet(p,vec3(0.80,0.18,0.57),vec3(-0.12,0.98,-0.14),1.5,px,hole),sheet(p,vec3(-0.55,0.35,0.76),vec3(0.30,0.93,-0.21),2.1,px,hole))*smoothstep(30.0,14.0,dist); below=max(sheet(q2,vec3(0.22,0.93,-0.29),vec3(0.75,0.03,0.66),1.9,px*1.6,c2),sheet(q2,vec3(-0.70,0.15,0.70),vec3(0.10,0.98,0.05),2.6,px*1.6,c1))*smoothstep(24.0,8.0,dist); }
		float air=0.0; if(near>0.0) for(int i=0;i<2;i++){ vec3 g=mix(q1,q2,float(i)*0.6)*vec3(17.0,8.0,17.0)*(1.0-0.30*float(i)), c=floor(g); vec3 j=vec3(hash13(c),hash13(c+7.0),hash13(c+13.0)); float r=length((g-c-0.25-0.5*j)*vec3(1.0,0.8,1.0)); air+=smoothstep(0.20*j.x+0.06,0.20*j.x+0.01,r)*step(0.45,hash13(c+21.0))*smoothstep(0.40,0.60,vnoise(g*vec3(0.05,0.16,0.05)+3.0))*(1.0-0.5*float(i)); } // 気泡は、浅い所と深い所に。見る向きで、ずれて動く
		vec3 deep=mix(vec3(0.008,0.11,0.34),vec3(0.05,0.36,0.62),smoothstep(0.25,0.75,c2)), c=mix(deep,vec3(0.28,0.62,0.86),smoothstep(0.45,0.82,c1)*0.75); c*=0.72+0.42*b3.x+0.20*s3.x; c=mix(c,vec3(0.62,0.80,0.90),below*0.45); c=mix(c,vec3(0.72,0.88,0.96),line*0.55); c+=air*vec3(0.42,0.52,0.58)*near;
		vec3 light=L*1.9+vec3(0.030,0.062,0.085)+day*(0.30+0.55*max(dot(N,normalize(vec3(0.8,0.55,0.1))),0.0)); o=c*light+deep*(L.g+L.b+day.b)*0.75*(0.4+c2); // 中を回ってにじむ光
		vec3 r=reflect(v,N); float f=0.04+0.75*pow(1.0-nv,5.0), glint=smoothstep(0.45,0.92,vnoise(r*vec3(3.2,5.0,3.2))); o+=(L*2.2+day*1.2+0.004)*f*(0.25+1.6*glint)+(L+day*0.7)*pow(glint,6.0)*0.10*mid;
	}
	if(k>0.001){ // 水晶: 平らな面ごとに、映るものと、中の割れ目が違う
		float hall=smoothstep(gate-2.0,gate+6.0,s), z=mix(0.075,0.034,hall); vec3 N=normalize(mix(n,flat_,step(u.y,0.999))), w=pow(abs(N),vec3(4.0)); w/=w.x+w.y+w.z; vec4 fa=texture(facets,p.yz*z)*w.x+texture(facets,p.zx*z)*w.y+texture(facets,p.xy*z)*w.z;
		vec3 q=p+refract(v,N,0.67)*mix(1.3,3.0,hall); float i1=texture(facets,vec2(q.x+q.z*0.7,q.y+q.z*0.3)*z*1.3).a, i2=texture(facets,vec2(q.z-q.x*0.4,q.x*0.3+q.y)*z*2.9+0.4).a, in_=i1*0.6+i2*0.4;
		float nv=clamp(dot(N,-v),0.0,1.0), f=0.05+0.75*pow(1.0-nv,4.0); vec3 r=reflect(v,normalize(N+(fa.rgb-0.5)*0.35)); float env=hash13(floor(r*vec3(3.1,2.3,2.7)+7.0)); vec3 hue=mix(vec3(0.05,0.30,0.40),vec3(0.09,0.13,0.42),smoothstep(0.35,0.65,vnoise(p*mix(0.16,0.05,hall))));
		vec3 g=hue*(0.10+0.55*fa.a*fa.a+2.6*in_*in_*in_)*L*2.6+hue*L*pow(i2,6.0)*3.0+L*f*env*env*3.4+day*vec3(0.06,0.10,0.12)*fa.a; // 曇った面の奥に、割れ目がかたまって光る
		if(N.y>0.8&&u.y>0.99&&u.y<1.2){ // 磨かれた切り株の床。柱が、縦の筋になって映る
			vec3 m=normalize(r+(fa.rgb-0.5)*vec3(0.10,0.0,0.10)); float run=max(length(m.xz),0.01); vec2 d=m.xz/run; for(int i=0;i<12;i++){ vec2 to=posts[i].xy-p.xz; float t=dot(to,d), off=abs(to.x*d.y-to.y*d.x), y=t*m.y/run; if(t>0.0) g+=stone(posts[i].w)*smoothstep(posts[i].z*1.15,posts[i].z*0.65,off)*exp(-y/9.0)*(0.35+0.9*in_)*(0.10+1.5*f)*lit*1.5; }
			g*=0.85+0.3*hash13(floor(vec3(UV2.x*97.0,UV2.y*31.0,1.0))); }
		if(u.y>1.2) g=vec3(0.02,0.28,0.40)*exp(-(p.y+17.4)*2.2)*(0.5+in_)*lit*1.3+g*0.25; // 割れ目の底にともる光
		if(hall<0.99){ // 通路の壁: 手前が一枚の紙に見えないよう、明るさをならし、面の縁の細い光と、奥の細かな傷を重ねる
			vec3 q3=p+refract(v,N,0.67)*0.35; float i3=texture(facets,vec2(q3.x+q3.z*0.6,q3.y+q3.x*0.35)*0.33).a, i4=texture(facets,vec2(q3.z-q3.x*0.5,q3.y*0.8+q3.x*0.3)*0.71+0.2).a, near=smoothstep(12.0,2.0,dist);
			float edge=0.0; if(near>0.0){ // 絵を斜めに少しずつずらして読んだ差が、面の縁。画素の差から作ると、近くで階段に見える
				vec2 c=(w.x>w.y&&w.x>w.z?p.yz:w.y>w.z?p.zx:p.xy)*z; float e=max(0.0011,length(fwidth(p))*z*0.5); edge=near*smoothstep(0.10,0.55,length(textureLod(facets,c+e,0.0).rgb-textureLod(facets,c-e,0.0).rgb)+length(textureLod(facets,c+vec2(e,-e),0.0).rgb-textureLod(facets,c-vec2(e,-e),0.0).rgb)); }
			vec3 h=g/(1.0+1.5*max(g.r,max(g.g,g.b)));
			h*=mix(1.15,0.55+0.95*i3*i3+0.60*i4*i4,0.45+0.55*near); h+=hue*L*pow(i4,7.0)*1.6*near+(hue+0.04)*(L+0.05)*edge*1.2; g=mix(h,g,hall); }
		o=mix(o,g,k); }
	for(int i=0;i<2;i++) if(bolts[i].w>0.0){ // 飛ぶ光の輪が、床と壁を照らし、磨かれた床に映る
		vec3 to=bolts[i].xyz-p, r=reflect(v,n); float d2=dot(to,to); o+=(o*5.0+vec3(0.10,0.14,0.18))/(1.0+d2/26.0)+vec3(0.55,0.70,0.85)*step(0.8,n.y)*step(0.0,dot(to,r))*smoothstep(3.8,1.0,length(cross(to,r)))*exp(-d2/1100.0); }
	if(marked>0&&n.y>0.3&&p.y<-14.0&&s>gate-2.0) for(int i=0;i<marked;i++){ // 床の色に埋もれないよう、円の中を暗く沈め、橙の縁で囲む。内から広がる輪が縁に着いた時が、当たる時
		vec4 m=marks[i]; float d=length(p.xz-m.xy), w=0.10+fwidth(d); if(d>m.z+1.5) continue;
		o=mix(o,o*0.18+vec3(0.16,0.030,0.0)*(0.4+m.w),smoothstep(m.z+0.1,m.z-0.1,d)); o+=vec3(1.7,0.52,0.08)*(smoothstep(w+0.06,w-0.04,abs(d-m.z))*(0.8+0.8*m.w)+smoothstep(w,0.0,abs(d-m.z*m.w))*0.8+0.20*exp(-abs(d-m.z)*2.2)); }
	o*=mix(1.0,0.10,smoothstep(5.0,17.0,s)*smoothstep(46.0,54.0,eye.x)); // 明るい外に立つ目には、割れ目の奥は暗い
	ALBEDO=deepen(o,dist);
}
