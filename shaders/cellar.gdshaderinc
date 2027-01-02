// 溶岩の火山の奥の洞窟。黒くなめらかに固まった岩と、床の割れ目を流れる赤い筋。筋はどれも、部屋のまん中へ集まる (world/cellar.py、life/umbra.gd)。位置と向きは、遺産の節の座標。先に screen、noise を読むこと
const vec3 HALL=vec3(-54.0,11.6,-2.0); // 部屋のまん中の床
global uniform float game_time;
uniform vec4 gleam=vec4(0.0); // 開いた塊からもれる、よその空の明かり [中心, 強さ]
uniform vec4 shade=vec4(0.0); // 床を掃く影 [向き (ラジアン), 半幅 (m), 濃さ, 先の曲がり (なぞる向きへ)]
uniform float hush=0.0; // 部屋の赤い明かりが沈む度合い
uniform float quench=0.0; // 登場の場面で、明かりがまん中へ飲まれていく度合い。0〜7 は消えた筋の数、7〜8 で残りも沈む。ふだんは 0
float rest(){ float k=1.0-clamp(quench-7.0,0.0,1.0); return k*k; }
// まん中から far m の所に残る、k 番目の筋の光。外の端から、明るい波がまん中へ走り、通った後が消える。入口に近い筋から、左右交互に消えていき、奥の筋が最後
float drunk(float k,float far){
	k=mod(k+3.0,7.0)-3.0; float q=clamp(quench-(6.0-2.0*abs(k)+(k<0.0?1.0:0.0)),0.0,1.0), edge=mix(18.0,-3.0,q);
	return smoothstep(edge,edge-2.5,far)*(1.0+0.8*smoothstep(edge-6.0,edge-2.5,far)*step(0.001,q)); }
float left_(float turn,float far){ // 隣の筋との境は、ぼかす
	if(quench<=0.0) return 1.0; float u=turn*7.0/6.28318+0.5, k=floor(u), f=u-k; return mix(drunk(k,far),drunk(f<0.5?k-1.0:k+1.0,far),0.5*smoothstep(0.32,0.0,min(f,1.0-f))); }
// 床の筋 [光の強さ, 筋までの近さ, 残っている光]
vec3 veins(vec3 p,float f,float ff){ // f、ff: 岩の粗い模様と細かな模様
	vec2 q=p.xz-HALL.xz; float far=length(q), turn=atan(q.y,q.x); q+=(vec2(vnoise(vec3(p.xz*0.42,1.0)),vnoise(vec3(p.xz*0.42,5.0)))-0.5)*3.4; turn+=(vnoise(vec3(p.xz*0.24,9.0))-0.5)*1.5;
	float a=(fract(turn*7.0/6.28318+0.5)-0.5)*far*0.9, b=(vnoise(vec3(q*0.50,3.0))-0.5)*3.4, sa=abs(a)+0.10*smoothstep(6.0,14.0,far), sb=abs(b)+0.18; float gap=min(sa,sb), rough=(ff-0.5)*0.14;
	float wide=0.13+0.10*f; float flow=0.55+0.45*sin(far*1.1+game_time*0.55+f*4.0); // 光が、まん中へ流れこむ
	float px=sa<sb?length(vec2(dFdx(a),dFdy(a))):length(vec2(dFdx(b),dFdy(b))), most=max(wide,min(px,2.0*max(length(dFdx(p.xz)),length(dFdy(p.xz))))*2.2); // 遠くで画素より細くなる分は、画素の幅まで広げ、その分だけ暗くして、点線に見せない
	float left=left_(turn,far); return vec3(smoothstep(most,most*0.25,gap+rough*wide/most)*(wide/most)*flow*smoothstep(15.5,11.0,far)*left,gap,left); }
float swept(vec3 p){ // 影の中なら 1。まん中から外へ伸び、先ほど、なぞる向きへ曲がる
	if(shade.z<=0.0) return 0.0; vec2 q=p.xz-HALL.xz; float far=length(q); float a=shade.x+shade.w*far*0.035; vec2 d=vec2(cos(a),sin(a)); float along=dot(q,d), off=abs(q.x*d.y-q.y*d.x); return shade.z*smoothstep(HALL.y+4.0,HALL.y+2.0,p.y)*step(0.0,along)*smoothstep(shade.y,shade.y*0.72,off)*smoothstep(0.6,2.2,far); }
uniform vec4 route[7]; // 洞窟の道筋 [中心, 半径] (Lava.CELLAR)。一つめが入口
// 入口から何 m 奥か。洞窟の外なら 0。割れ口だけが使う。ほかの面は、頂点が持つ
float inside(vec3 p){
	float done=0.0, best=2.5, deep=0.0;
	for(int i=0;i<6;i++){ vec3 a=route[i].xyz, d=route[i+1].xyz-a; float l=max(length(d),0.01), t=clamp(dot(p-a,d)/(l*l),0.0,1.0), gap=distance(p,a+d*t)-mix(route[i].w,route[i+1].w,t); if(gap<best){ best=gap; deep=done+t*l; } done+=l; }
	return deep; }
vec3 cellar(vec3 p,vec3 n,vec3 view,float deep){
	const vec3 sky=vec3(0.50,0.56,0.62); float dark=1.0-swept(p), in_=smoothstep(18.0,34.0,deep), red=in_*(1.0-0.75*hush);
	vec3 e=vec3(0.020,0.019,0.022)+sky*(max(-n.x,0.0)*0.8+0.2)*exp(-deep*0.17)*1.5;
	e+=vec3(0.80,0.13,0.02)*(0.15+1.1*pow(0.5+0.5*n.x,2.0))*smoothstep(26.0,14.0,deep)*smoothstep(0.0,14.0,deep)*0.5; // 奥の溶岩の明かりが、道をつたって入口までもれる
	e+=red*vec3(0.80,0.115,0.018)*(0.55-0.45*n.y)*exp(-max(p.y-HALL.y,0.0)*0.30)*0.42*smoothstep(19.0,9.0,distance(p.xz,HALL.xz))*(1.0-min(quench/7.0,1.0)); // 床の筋からの照り返し
	vec3 l=HALL+vec3(11.5,2.0,1.0)-p; float d=length(l); e+=red*vec3(1.0,0.20,0.035)*(max(dot(n,l/d),0.0)*0.85+0.15)*44.0/(d*d+7.0)*exp(-d*0.09); // 奥の壁ぎわの、溶岩のたまり
	l=gleam.xyz-p; d=length(l); l/=d; vec3 pale=vec3(0.80,0.90,0.62)*gleam.w; e+=pale*(max(dot(n,l),0.0)*0.9+0.1)*11.0/(d*d+10.0)*dark; e*=mix(0.12,1.0,dark)*rest();
	return e; }
vec3 sheen(vec3 p,vec3 n,vec3 view){ // 黒く磨かれた岩に映る明かり
	vec3 r=reflect(-view,n), l=normalize(HALL+vec3(11.5,2.0,1.0)-p), g=normalize(gleam.xyz-p); return rest()*(vec3(1.0,0.20,0.035)*(1.0-0.75*hush)*pow(max(dot(r,l),0.0),14.0)*0.10+vec3(0.80,0.90,0.62)*gleam.w*pow(max(dot(r,g),0.0),18.0)*0.07*(1.0-swept(p))); }
