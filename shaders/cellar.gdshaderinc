// 溶岩の火山の奥の洞窟。黒くなめらかに固まった岩と、床の割れ目を流れる赤い筋。筋はどれも、部屋のまん中へ集まる (world/cellar.py、life/umbra.gd)。位置と向きは、遺産の節の座標。先に screen、noise を読むこと
const vec3 HALL=vec3(-54.0,11.6,-2.0); // 部屋のまん中の床
global uniform vec3 sky_up; global uniform vec3 air_sun; global uniform float game_time;
uniform vec4 gleam=vec4(0.0); // 開いた塊からもれる、よその空の明かり [中心, 強さ]
uniform vec4 shade=vec4(0.0); // 床を掃く影 [向き (ラジアン), 半幅 (m), 濃さ, 先の曲がり (なぞる向きへ)]
uniform float hush=0.0; // 部屋の赤い明かりが沈む度合い
// 床の筋 [光の強さ, 筋までの近さ]
vec2 veins(vec3 p,float f,float ff){ // f、ff: 岩の粗い模様と細かな模様
	vec2 q=p.xz-HALL.xz; float far=length(q), turn=atan(q.y,q.x); q+=(vec2(vnoise(vec3(p.xz*0.42,1.0)),vnoise(vec3(p.xz*0.42,5.0)))-0.5)*3.4; turn+=(vnoise(vec3(p.xz*0.24,9.0))-0.5)*1.5;
	float a=abs(fract(turn*7.0/6.28318+0.5)-0.5)*far*0.9, b=abs(vnoise(vec3(q*0.50,3.0))-0.5)*3.4; float gap=min(a+0.10*smoothstep(6.0,14.0,far),b+0.18), rough=(ff-0.5)*0.14;
	float wide=0.13+0.10*f; float flow=0.55+0.45*sin(far*1.1+game_time*0.55+f*4.0); // 光が、まん中へ流れこむ
	float px=1.2*max(length(dFdx(p.xz)),length(dFdy(p.xz))), most=max(wide,px*1.3); // 遠くで画素より細くなる分は、太く淡くして、途切れさせない
	return vec2(smoothstep(most,most*0.25,gap+rough*wide/most)*mix(1.0,wide/most,0.75)*flow*smoothstep(15.5,11.0,far),gap); }
float swept(vec3 p){ // 影の中なら 1。まん中から外へ伸び、先ほど、なぞる向きへ曲がる
	if(shade.z<=0.0) return 0.0; vec2 q=p.xz-HALL.xz; float far=length(q); float a=shade.x+shade.w*far*0.035; vec2 d=vec2(cos(a),sin(a)); float along=dot(q,d), off=abs(q.x*d.y-q.y*d.x); return shade.z*smoothstep(HALL.y+4.0,HALL.y+2.0,p.y)*step(0.0,along)*smoothstep(shade.y,shade.y*0.72,off)*smoothstep(0.6,2.2,far); }
uniform vec4 route[7]; // 洞窟の道筋 [中心, 半径] (Lava.CELLAR)。一つめが入口
// 入口から何 m 奥か。洞窟の外なら 0。割れ口だけが使う。ほかの面は、頂点が持つ
float inside(vec3 p){
	float done=0.0, best=2.5, deep=0.0;
	for(int i=0;i<6;i++){ vec3 a=route[i].xyz, d=route[i+1].xyz-a; float l=max(length(d),0.01), t=clamp(dot(p-a,d)/(l*l),0.0,1.0), gap=distance(p,a+d*t)-mix(route[i].w,route[i+1].w,t); if(gap<best){ best=gap; deep=done+t*l; } done+=l; }
	return deep; }
float daytime(){ return smoothstep(-0.14,0.25,dot(air_sun,sky_up)); }
vec3 cellar(vec3 p,vec3 n,vec3 view,float deep){
	vec3 sky=mix(vec3(0.10,0.14,0.22),vec3(0.50,0.56,0.62),daytime()); float dark=1.0-swept(p), in_=smoothstep(18.0,34.0,deep), red=in_*(1.0-0.75*hush);
	vec3 e=vec3(0.020,0.019,0.022)+sky*(max(-n.x,0.0)*0.8+0.2)*exp(-deep*0.17)*1.5;
	e+=vec3(0.80,0.13,0.02)*(0.15+1.1*pow(0.5+0.5*n.x,2.0))*smoothstep(26.0,14.0,deep)*smoothstep(0.0,14.0,deep)*(1.0-0.5*daytime()); // 奥の溶岩の明かりが、道をつたって入口までもれる。夜は、遠くからも気になる
	e+=red*vec3(0.80,0.115,0.018)*(0.55-0.45*n.y)*exp(-max(p.y-HALL.y,0.0)*0.30)*0.42*smoothstep(19.0,9.0,distance(p.xz,HALL.xz)); // 床の筋からの照り返し
	vec3 l=HALL+vec3(11.5,2.0,1.0)-p; float d=length(l); e+=red*vec3(1.0,0.20,0.035)*(max(dot(n,l/d),0.0)*0.85+0.15)*44.0/(d*d+7.0)*exp(-d*0.09); // 奥の壁ぎわの、溶岩のたまり
	l=gleam.xyz-p; d=length(l); l/=d; vec3 pale=vec3(0.80,0.90,0.62)*gleam.w; e+=pale*(max(dot(n,l),0.0)*0.9+0.1)*11.0/(d*d+10.0)*dark; e*=mix(0.12,1.0,dark);
	return e; }
vec3 sheen(vec3 p,vec3 n,vec3 view){ // 黒く磨かれた岩に映る明かり
	vec3 r=reflect(-view,n), l=normalize(HALL+vec3(11.5,2.0,1.0)-p), g=normalize(gleam.xyz-p); return vec3(1.0,0.20,0.035)*(1.0-0.75*hush)*pow(max(dot(r,l),0.0),14.0)*0.10+vec3(0.80,0.90,0.62)*gleam.w*pow(max(dot(r,g),0.0),18.0)*0.07*(1.0-swept(p)); }
