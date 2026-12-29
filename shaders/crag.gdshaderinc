// 空中に開く陣の図形。割れた岩の縁、星の軌道、熱の筋、岩の割れ目。p は -1..1。戻り値は (線の明るさ, 線のまわりの光, 焼けた中心の明るさ, 陣があるか)
// open: 中心から外へ描かれる。gone: 縁からほどける。hot: CORE の内側が焼ける。noise.gdshaderinc を先に読むこと
const float CORE=0.68; // 物が抜ける所の半径 (Gate.CORE と同じ)
float ch(float x){ return fract(sin(x*91.7+2.3)*43758.5453); }
vec4 crag(vec2 p,float open,float gone,float hot,float t){
	float r=length(p); float tw=gone*r*r*0.9; p=mat2(vec2(cos(tw),sin(tw)),vec2(-sin(tw),cos(tw)))*p; // ほどけるとき、外ほどねじれて流れる
	float aa=(fwidth(p.x)+fwidth(p.y))*0.7, an=atan(p.y,p.x)/6.2831853+0.5; vec2 s=vec2(0.0);
	float n=vnoise(vec3(p*9.0,1.0)), fine=vnoise(vec3(p*34.0,4.0));
	// 縁: 割れた岩の口のような、不ぞろいな多角の輪。太い線と、内側の細い線
	float f=an*13.0, i=floor(f), c=mix(ch(i),ch(mod(i+1.0,13.0)),fract(f)); float rim=0.90+0.07*c;
	float d=abs(r-rim); float w=0.013+0.012*ch(i+20.0); s+=vec2(smoothstep(w+aa,w*0.5,d),exp(-d*26.0)*0.45);
	d=abs(r-rim+0.05); s.x+=smoothstep(0.003+aa,0.001,d)*min(1.0,0.012/aa)*step(0.25,ch(floor(an*41.0)));
	// 熱の筋: 縁から内へ、尾を引いて流れこむ
	float k=an*96.0, id=floor(k), len=0.05+0.16*ch(id+7.0), q=(rim-0.06-r)/len; float run=fract(ch(id)+t*0.35);
	if(q>0.0&&q<1.0) s.x+=smoothstep(0.32,0.05,abs(fract(k)-0.5)+q*0.25)*(1.0-q)*(0.25+0.75*smoothstep(0.35,0.0,abs(q-run)))*min(1.0,0.02/aa);
	// 星の軌道: 傾きの違う三つの長円と、その上を巡る星
	for(int j=0;j<3;j++){
		float a=float(j)*1.13+0.3+t*0.05; vec2 e=vec2(cos(a)*p.x+sin(a)*p.y,cos(a)*p.y-sin(a)*p.x)-vec2(0.09,0.0); vec2 ab=vec2(0.75-0.05*float(j),0.47+0.06*float(j));
		float m=length(e/ab); d=abs(m-1.0)*m/max(length(e/(ab*ab)),1e-3); s+=vec2(smoothstep(0.0055+aa,0.002,d)*min(1.0,0.022/aa+0.3),exp(-d*38.0)*0.25);
		float go=t*(0.9-0.2*float(j))+float(j)*2.4; vec2 o=e-ab*vec2(cos(go),sin(go)); d=length(o)-0.026; s+=vec2(smoothstep(aa,-aa,d)+smoothstep(0.004+aa,0.0,abs(d-0.022))*0.7,exp(-max(d,0.0)*22.0)*0.5);
	}
	// 割れ目: 中心から折れ曲がって走り、外ほど細い
	f=an*9.0+(vnoise(vec3(r*7.0,floor(an*3.0),2.0))-0.5)*0.9*smoothstep(0.05,0.3,r)+(vnoise(vec3(p*16.0,8.0))-0.5)*0.35; i=mod(floor(f),9.0);
	float reach=0.36+0.34*ch(i+3.0); d=abs(fract(f)-0.5)/9.0*6.2831853*r; w=0.016*(1.0-r/reach);
	if(r<reach) s+=vec2(smoothstep(w+aa,w*0.4,d)*smoothstep(0.0,0.08,r),exp(-d*30.0)*0.35*(1.0-r/reach));
	// 焼けた中心: 黒い皮の割れ目から、赤い熱がのぞく
	float in_core=smoothstep(CORE+0.02,CORE-0.03,r+(n-0.5)*0.05); float melt=in_core*hot*(0.35+1.1*smoothstep(0.09,0.0,abs(n-0.5))+0.5*fine+0.9*smoothstep(CORE-0.16,CORE,r));
	float front=open*1.12-r-(n-0.5)*0.10, left=(1.0-gone)*1.18-r-(fine*0.6+n*0.4)*0.18*step(0.001,gone);
	float shown=smoothstep(0.0,0.02,front)*smoothstep(0.0,0.02,left);
	s.x+=(smoothstep(0.09,0.0,front)*step(open,0.999)+smoothstep(0.07,0.0,left)*step(0.001,gone))*(0.35+fine)*step(r,rim); // 描かれていく先と、ほどけていく縁は明るい
	s.y*=smoothstep(1.0,0.9,r); // 光のにじみが、板の角で切れない
	return vec4(s,melt,step(r,rim+0.03))*shown;
}
