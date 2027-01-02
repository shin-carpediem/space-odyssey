// グランドキャニオンの岩。外の崖も、奥の洞窟も、そこで息をする岩肌も、同じ岩で、同じ明かりで照らす。先に screen、noise を読むこと
// 位置と向きは、すべて遺産の節の座標
uniform vec3 base:source_color=vec3(0.56,0.30,0.19); uniform float fresh=0.0; // かけらの色 / 割れ口
global uniform vec3 sky_up; global uniform vec3 air_sun; global uniform float wetness;
uniform vec4 way[7]; // 洞窟の道筋 [中心, 半径] (Wonders.CAVE)。一つめが入口
uniform vec4 ember=vec4(0.0); // 奥の壁の割れ目からもれる光の [中心, 強さ] (life/breather.gd)
uniform vec4 rake=vec4(0.0); // 登場の場面で、壁のふくらみを横から照らす光の [中心, 強さ] (life/intro_canyon.gd)。ふだんは 0
// 入口から何 m 奥か。洞窟の外なら 0
float inner(vec3 p){
	float done=0.0, best=1.5, deep=0.0; if(p.y>19.0||distance(p.xz,vec2(-18.0,-32.0))>46.0) return 0.0; // 谷のほとんどは、ここで終わる
	for(int i=0;i<6;i++){ vec3 a=way[i].xyz, d=way[i+1].xyz-a; float l=length(d), t=dot(p-a,d)/(l*l);
		if(i>0||t>=0.0){ t=clamp(t,0.0,1.0); float gap=distance(p,a+d*t)-mix(way[i].w,way[i+1].w,t); if(gap<best){ best=gap; deep=done+t*l; } } done+=l; }
	return deep;
}
const vec3 SUN=vec3(0.6987,0.6189,0.3593); const float TOP=14.6; const vec4 SLIT=vec4(-14.0,-57.0,3.0,7.5); // 天井の裂け目の光の来る向き / 裂け目の [x, z, 半幅, 半分の長さ] (canyon.py と同じ)
float daytime(){ return 0.0; } // 世界に夜はないが、洞窟の中は、月明かりのような青い暗さのまま
vec3 daylit(){ return mix(vec3(0.12,0.17,0.27),vec3(0.50,0.56,0.62)*(1.0-0.4*wetness),daytime()); }
vec3 shaftlight(){ return mix(vec3(0.50,0.72,1.15),vec3(2.3,2.0,1.6)*(1.0-0.55*wetness),daytime()); } // 昼は日の光、夜は月明かり
// 裂け目から落ちる光の帯の中なら 1。帯は、奥の壁を右上から左下へ斜めによぎる
float beam(vec3 p,float soft_){ vec2 q=p.xz+SUN.xz*(TOP-p.y)/SUN.y-SLIT.xy; q.x+=(vnoise(vec3(q.y*0.7,3.0,1.0))-0.5)*1.8; float r=max(1.0-q.y*q.y/(SLIT.w*SLIT.w),0.0); return smoothstep(soft_,-soft_,abs(q.x)-SLIT.z*sqrt(r))*smoothstep(0.0,0.25,r); }
// 目が慣れて、ようやく見える明かり。入口からの空の明るさは、奥へ回り込むほど弱る。clear は、ふくらんだ壁の影になっていない度合い
vec3 cavern(vec3 p,vec3 n,float deep,float clear){
	vec3 sky=daylit(), to=normalize(mix(way[1].xyz+vec3(0.0,1.5,6.0),way[4].xyz+vec3(0.0,1.0,0.0),smoothstep(20.0,32.0,deep))-p);
	vec3 e=vec3(0.030,0.031,0.036)*(0.65+0.35*n.y)+sky*(max(dot(n,to),0.0)*0.8+0.2)*(exp(-deep*0.17)*1.5+0.03*smoothstep(62.0,24.0,deep));
	float in_=smoothstep(24.0,36.0,deep), side=max(dot(n,SUN),0.0);
	e+=in_*vec3(0.036,0.045,0.062)*(0.5-0.5*n.x); // 光の帯の外でも、縞がうっすら読めるように
	if(in_>0.0){ vec3 sun=shaftlight(); vec3 l=vec3(-25.0,3.2,-60.0)-p; float d=dot(l,l);
		e+=in_*sun*(side*clear*(1.25*beam(p,0.7)+0.20+0.16*smoothstep(12.0,2.0,distance(p.xz,vec2(-17.0,-60.0))))+vec3(1.0,0.82,0.62)*(max(dot(n,l*inversesqrt(d)),0.0)*0.85+0.15)*3.6/(d+26.0)); // 帯そのもの / 裂け目のまわりの空の明るさ / 照らされた砂からの照り返し
		if(p.y>13.0) e+=in_*sun*2.5*smoothstep(14.5,23.0,p.y); }
	if(rake.w>0.0){ vec3 k=rake.xyz-p; float w=length(k); e+=vec3(0.62,0.74,1.0)*rake.w*max(dot(n,k/w),0.0)*60.0/(w*w+30.0); }
	vec3 g=ember.xyz-p; float r=length(g); return e+vec3(0.62,0.17,0.035)*ember.w*(max(dot(n,g/r),0.0)*0.8+0.2)*9.0/(r*r+9.0);
}
// 粗い方から何段かだけ重ねた模様。残りの段は、平均の明るさだけを足す
float grain(vec3 p,int many){ float a=0.5,s=0.0; for(int i=0;i<many;i++){ s+=a*vnoise(p); p=p*2.03+17.1; a*=0.5; } return s+a-0.016; }
// 岩の色と凹凸 h (m)。画面を広く占めるので、細かな模様は近くだけで計算する。三つの模様は、細かさが重ならないだけの段にする
vec3 rock(vec3 p,vec3 n,vec3 c,float dist,bool hall,out float h){
	if(hall){ float f=grain(p*2.4,2), ff=vnoise(p*10.0), close=smoothstep(14.0,5.0,dist), fg=close>0.0?vnoise(p*41.0):0.5; h=(f*0.12+ff*0.03)+fg*0.010*close; return c*mix(0.55,1.35,f)*(0.75+0.5*ff)*mix(1.0,0.75+0.5*fg,close); } // 磨かれた部屋。画面を埋めるので、細かな段は減らす。縞は strata が描く
	float near=smoothstep(45.0,5.0,dist), mid=smoothstep(110.0,30.0,dist), g=vnoise(p*0.9);
	float f=grain(p*2.4,mid>0.0?3:2), ff=mid>0.0?grain(p*9.0,3):0.5, fg=near>0.0?grain(p*38.0,2):0.5;
	c*=mix(0.55,1.35,f)*mix(1.0,0.75+0.5*ff,mid)*mix(1.0,0.7+0.6*fg,near); h=(f*0.12+ff*0.04)*mid+fg*0.012*near;
	float y=p.y+((g-0.5)*2.0+vnoise(p*0.05)*5.0)*0.22; // 色の濃い層と薄い層が、壁に水平に重なる
	return c*mix(1.0,mix(0.64,1.28,smoothstep(0.25,0.75,vnoise(vec3(y*0.33,3.0,1.0))*0.65+vnoise(vec3(y*1.1,7.0,1.0))*0.35)),smoothstep(0.97,0.8,n.y));
}
// 月明かりと朝夕の靄の中では、赤い岩も色を失う。白い岩は、日なたで陰影が残る明るさに収める
vec3 aired(vec3 c){
	float e=dot(sky_up,air_sun), dark=smoothstep(0.05,-0.25,e); vec3 grey=vec3(dot(c,vec3(0.25,0.55,0.2)));
	c=mix(c,grey*mix(vec3(1.12,1.0,0.88),vec3(0.92,1.0,1.1),dark),0.65*smoothstep(0.36,0.08,e)+0.15*dark); if(fresh>0.0) c=mix(c,grey*vec3(0.92,1.0,1.1),dark)*(1.0-0.45*dark);
	float top=max(c.r,max(c.g,c.b)); return c/(1.0+0.4*top*top);
}
// 磨かれた部屋の岩に浮き出る、細い地層の縞
float bands(float y){ return mix(0.50,1.45,smoothstep(0.34,0.64,vnoise(vec3(y*1.7,3.0,9.0)))); }
float strata(vec3 p){ return bands(p.y+vnoise(p*0.16)*2.6); }
// 足もとの数 m だけに見える、砂粒と小石 [凹凸 (m), 明るさ]
vec2 grit(vec2 q,float dist){
	float close=smoothstep(11.0,3.0,dist); if(close<=0.0) return vec2(0.0,1.0);
	float sand=vnoise(vec3(q*38.0,1.0))*0.6+vnoise(vec3(q*95.0,4.0))*0.4*smoothstep(6.0,2.0,dist), speck=smoothstep(0.80,0.93,vnoise(vec3(q*55.0,7.0)));
	vec2 r=vec2(0.0,mix(0.72,1.30,sand)*(1.0-0.45*speck)); r.x=sand*0.010;
	for(int i=0;i<2;i++){ float size=i==0?0.42:0.17; vec2 c=floor(q/size), f=q/size-c; vec3 s=vec3(c,float(i)*7.0+2.0); if(hash13(s)>(i==0?0.30:0.45)) continue; // 小石は、升ごとに多くて一つ
		float wide=0.09+0.13*hash13(s+3.0), turn=hash13(s+5.0)*6.283; vec2 d=f-0.27-0.46*vec2(hash13(s+9.0),hash13(s+13.0)); vec2 e=vec2(d.x*cos(turn)+d.y*sin(turn),(d.y*cos(turn)-d.x*sin(turn))*1.5); e+=(vnoise(vec3(q*30.0,2.0))-0.5)*wide*0.6;
		float l=length(e)/wide, on=smoothstep(1.0,0.82,l), under=smoothstep(1.7,0.9,length(e+vec2(0.0,0.02))/wide); r.x+=on*sqrt(max(1.0-l*l,0.0))*wide*size*1.1; r.y=mix(r.y*(1.0-0.40*under),mix(0.42,1.05,hash13(s+17.0))*(0.8+0.4*sand),on); }
	return vec2(r.x*close,mix(1.0,r.y,close)); }
// 部屋の床の砂 [凹凸 (m), 明るさ]。風紋が奥の壁へ平行に並び、流れた砂の筋が壁へ集まる
vec2 dune(vec3 p,float dist){
	vec2 q=p.xz-vec2(-21.0,-68.0); float far=length(q), turn=atan(q.x,q.y); float fine=smoothstep(34.0,8.0,dist);
	float wave=far*4.2+vnoise(vec3(p.xz*0.38,2.0))*5.4, r=abs(fract(wave/6.2832)*2.0-1.0); r=r*r*(3.0-2.0*r);
	float run=far<26.0?smoothstep(0.54,0.80,vnoise(vec3(turn*34.0+wave*0.10,far*0.16,1.0)))*smoothstep(26.0,12.0,far):0.0;
	vec2 g=grit(p.xz,dist); return vec2(g.x+r*0.13*fine*(1.0-0.8*run)+run*0.09,mix(1.0,0.72,run)*mix(1.0,0.72+0.5*r,fine)*g.y); }
