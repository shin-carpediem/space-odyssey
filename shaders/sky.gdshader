shader_type sky;
global uniform float game_time;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "air.gdshaderinc"
uniform sampler2D milky:repeat_enable,filter_linear; uniform vec3 moon=vec3(0,1,0); const float seed=3.7;
uniform float atmo; uniform vec3 atmo_col; uniform vec3 up=vec3(0,1,0); uniform vec3 sun=vec3(1,0,0); uniform float overcast=0.0; uniform float aurora=0.0;
uniform int style=0; // 地表の理屈 (alien.gdshaderinc) と対になる、星ごとの空の現象。番号は Themes.LOOK
// 月。日の当たる側だけが、昼は空の青の上に淡く、夜は明るく見える。戻り値は [明るさ, 星を隠す度合い]。海の並びは、ほんものの月に合わせる
const float MOON_R=0.0270;   // 見かけの半径 (ラジアン)。画面の広い視野では、ほんものどおりだと点にしか見えないので、6 倍
float sea(vec2 p,vec2 at,vec2 r){ vec2 q=(p-at)/r; return exp(-1.15*dot(q,q)); }
vec2 lune(vec3 d){
	vec3 x=normalize(cross(moon,vec3(0.0,1.0,0.0))), y=cross(x,moon); vec2 p=vec2(dot(d,x),dot(d,y))/MOON_R; float r=length(p); float disc=smoothstep(1.015,0.965,r); if(disc<=0.0||dot(d,moon)<0.0) return vec2(0.0);
	vec3 n=x*p.x+y*p.y-moon*sqrt(max(1.0-r*r,0.0)); float lit=0.034+smoothstep(-0.03,0.24,dot(n,sun)); // 欠けた側も、地球の照り返しでごくうっすら見える
	vec2 w=p+(vec2(fbm(vec3(p*2.3,7.0)),fbm(vec3(p*2.3,19.0)))-0.5)*0.62+(vec2(vnoise(vec3(p*9.0,11.0)),vnoise(vec3(p*9.0,23.0)))-0.5)*0.10; // 海は、ひとつながりの低い土地。七つの山を曲げた目盛りで足し合わせ、ひとつの高さで切るので、丸い形が残らない
	float low=sea(w,vec2(-0.30,0.42),vec2(0.34,0.32))+sea(w,vec2(0.20,0.42),vec2(0.21,0.20))+sea(w,vec2(0.40,0.14),vec2(0.27,0.21))+sea(w,vec2(0.76,0.28),vec2(0.10,0.13))+sea(w,vec2(0.62,-0.12),vec2(0.17,0.21))+sea(w,vec2(-0.62,0.10),vec2(0.25,0.52))*0.9+sea(w,vec2(-0.20,-0.32),vec2(0.33,0.22))*0.85;
	float m=smoothstep(0.20,0.62,low+(fbm(vec3(p*5.0,31.0))-0.5)*0.34)*(0.72+0.28*vnoise(vec3(p*4.0,5.0)));
	float ray=smoothstep(0.75,0.0,length(p-vec2(-0.08,-0.70)))*smoothstep(0.45,0.75,vnoise(vec3(atan(p.y+0.70,p.x+0.08)*5.0,1.0,2.0))); // 南のクレーターから広がる、明るい筋
	return vec2((0.92-0.46*m+0.16*ray+0.25*(vnoise(vec3(p*9.0,3.0))-0.5))*lit,1.0)*disc;
}
float arc(float x,float w){ return smoothstep(w,0.0,abs(x)); }
vec3 omen(vec3 d,vec3 air){
	float hh=clamp(dot(d,up),0.0,1.0); float clear=smoothstep(0.02,0.22,hh);
	vec3 zx=normalize(cross(up,vec3(0.31,0.8,0.52))), zy=cross(up,zx); vec2 z=vec2(dot(d,zx),dot(d,zy))/(hh+0.22); float t=game_time;
	if(style==1){ // 軌道に架かった一本の光の弧。日とは関わりなく、空を斜めに横切る
		vec3 ax=normalize(vec3(0.62,0.21,-0.76)); float lat=dot(d,ax)-0.16; air+=vec3(0.45,0.95,1.0)*(arc(lat,0.0035)*0.75+arc(lat,0.03)*0.07)*clear;
	}else if(style==2){ // 天を覆う六角の網を、信号が渡っていく
		vec2 q=z*3.2; const vec2 k=vec2(1.0,1.7320508); vec4 c=floor(vec4(q,q-vec2(0.5,1.0))/k.xyxy)+0.5; vec4 h=vec4(q-c.xy*k,q-(c.zw+0.5)*k); vec2 o=dot(h.xy,h.xy)<dot(h.zw,h.zw)?h.xy:h.zw; vec2 id=dot(h.xy,h.xy)<dot(h.zw,h.zw)?c.xy:c.zw+0.5; o=abs(o);
		float e=0.5-max(dot(o,k*0.5),o.x); float hot=pow(0.5+0.5*sin(t*0.7+hash13(vec3(id,1.0))*40.0),6.0); vec3 neon=mix(vec3(1.0,0.08,0.6),vec3(0.1,0.75,1.0),hash13(vec3(id,4.0)));
		air=air*vec3(0.42,0.30,0.55)+neon*(smoothstep(0.022,0.0,e)*(0.16+0.9*hot)+hot*0.07)*clear; air+=vec3(1.0,0.08,0.55)*pow(1.0-hh,9.0)*0.32;
	}else if(style==4){ // 煙の層の向こうで、空より大きな歯車が回る
		float smoke=fbm(vec3(z*1.3,t*0.01)); air*=mix(vec3(0.55,0.44,0.34),vec3(1.0,0.9,0.72),smoke);
		for(int i=0;i<3;i++){ float fi=float(i); vec2 c=vec2(cos(fi*2.2+0.6),sin(fi*2.2+0.6))*(1.0+0.35*fi); float r=0.95-0.22*fi; vec2 q=z-c; float l=length(q); float b=atan(q.y,q.x)+t*0.02*(mod(fi,2.0)*2.0-1.0)/r; float n=floor(r*30.0);
			float g=smoothstep(0.012,-0.012,l-r-0.05*smoothstep(-0.3,0.3,sin(b*n)))*smoothstep(-0.012,0.012,l-r*0.80); g=max(g,smoothstep(0.012,-0.012,l-r*0.80)*step(l,r*0.81)*smoothstep(0.06,0.04,abs(sin(b*2.5))*l)); g=max(g,smoothstep(0.012,-0.012,l-r*0.2)); air*=1.0-g*clear*(0.85-0.15*fi)*(1.2-0.7*smoke); }
	}
	return air;
}
// 夜空にかかる光の帳。高さ1から上へ立つ、うねる幕が何枚も並ぶとみなし、視線が幕を横切る所を探す。幕に沿う向きの濃淡は、天頂へ向かう縦の筋に見える
float fold(vec2 p,float fine){ float t=game_time; return (p.y+0.62*sin(p.x*0.75+p.y*0.35+t*0.021+seed)+fine*(0.24*sin(p.x*1.9-t*0.034+p.y*0.9)+0.07*sin(p.x*5.3+t*0.06)))/1.6; }
vec3 curtains(vec3 d){
	float hh=dot(d,up); if(hh<0.02) return vec3(0.0);
	vec3 zx=normalize(cross(up,vec3(0.31,0.8,0.52))), zy=cross(up,zx); vec2 q=vec2(dot(d,zx),dot(d,zy))/(hh+0.10);
	vec3 sum=vec3(0.0); float z0=1.0, fine=1.0/(1.0+0.06*dot(q,q)*dot(q,q)), f0=fold(q,fine); // 地平に近い遠くの幕は、細かい折れを省く
	for(int i=0;i<16;i++){
		float z1=z0*1.064; float f1=fold(q*z1,fine); float id=floor(max(f0,f1));
		if(floor(f0)!=floor(f1)){
			float k=(id-f0)/(f1-f0); float z=mix(z0,z1,k); float x=q.x*z; float gap=abs(fold(q*(z+0.032),fine)-fold(q*(z-0.032),fine)); float thick=min(0.048/gap,1.5)*smoothstep(0.003,0.028,gap); // 幕を斜めに見る所ほど、重なって明るい。折り返しのふちは、刻みの荒さが見えないよう薄くする
			float ray=vnoise(vec3(x*13.0,id*7.0,game_time*0.10)); float wide=vnoise(vec3(x*0.8+game_time*0.01,id*5.0,seed));
			float tall=(z-1.0)/(0.35+0.75*ray*wide+0.25*wide); float lit=smoothstep(0.0,0.035,z-1.0)*smoothstep(1.6,0.8,z-1.0)*exp(-tall*2.0)*(0.35+0.9*ray)*smoothstep(0.16,0.58,wide)*thick;
			sum+=mix(vec3(0.015,0.66,0.17),vec3(0.34,0.10,0.36),smoothstep(0.28,0.85,z-1.0))*lit;
		}
		z0=z1; f0=f1;
	}
	return (1.0-exp(-sum*1.1))*vec3(0.55,0.62,0.55)*smoothstep(0.02,0.16,hh); // 重なっても白く飛ばない
}
// 目に見える星。ほとんどは白く暗く、明るいものほど少なく、大きく、色が濃い (青白か橙)
vec3 points(vec3 d,float fine,float rare){
	vec3 p=d*fine; vec3 ip=floor(p); float r=hash13(ip+3.0); if(r<rare) return vec3(0.0);
	float g=pow((r-rare)/(1.0-rare),7.0); vec3 o=ip+vec3(hash13(ip+7.0),hash13(ip+13.0),hash13(ip+29.0))*0.4+0.3; float far=length(o); if(abs(far-fine)>0.17) return vec3(0.0); // 視線の届く殻の上にある星だけ。外れた星は、芯のない淡い丸に見える
	float px=170.0/fine; float l=length(p-o*fine/far)*px; float hue=hash13(ip+51.0);
	vec3 tint=mix(vec3(0.88,0.93,1.0),hue<0.32?vec3(1.0,0.60,0.30):vec3(0.52,0.72,1.0),smoothstep(0.0,0.5,g)*step(abs(hue-0.40),0.36)*0.85);
	return tint*(smoothstep(0.17+0.13*g,0.0,l)*(0.014+0.13*pow(hash13(ip+91.0),4.0)+2.0*g)+g*0.05*smoothstep(1.0,0.0,l/(px*0.22+0.15)));
}
void sky(){
	vec3 d=EYEDIR; vec3 c=vec3(0.0); vec3 st=vec3(0.0); float e=dot(up,sun); float day=smoothstep(-0.2,0.25,e);
	if(atmo*day<0.999){ // 天の川と星。昼の空の底では空の光に消えるので、調べない
		const vec3 POLE=vec3(0.36,0.79,0.50), CORE=vec3(-0.77,-0.05,0.63); // 天の川の面の向きと、いちばん明るい銀河のまん中
		float night=earthly*atmo*smoothstep(0.05,-0.2,dot(up,sun)); float low=1.0-night*0.72*(1.0-smoothstep(0.0,0.20,dot(d,up))); // 地平の近くは厚い空気に沈む
		float b=asin(clamp(dot(d,POLE),-1.0,1.0))/0.3927; // 絵の縦は ±22.5 度
		if(abs(b)<1.0){ float l=atan(dot(d,cross(POLE,CORE)),dot(d,CORE)); float m=textureLod(milky,vec2(l/6.2832+0.5,b*0.5+0.5),0.0).r; m*=m; // 一つずつ撒いた暗い星の重なり (world/milky.py)
			float heart=exp(-l*l*1.6)*exp(-b*b*5.0); c=m*mix(vec3(0.44,0.55,0.80),vec3(0.86,0.70,0.50),heart)*(0.76+0.32*heart)*low; }
		st=(points(d,170.0,0.84)*0.8+points(d,43.0,0.93)*2.6)*(0.55+1.45*night)*low;
	}
	c*=1.0-0.6*aurora*atmo; // オーロラの夜は、天の川をひかえる
	float hz=pow(1.0-clamp(dot(d,up),0.0,1.0),3.0);
	vec3 air;
	if(earthly>0.5){ air=earth_air(d); st*=mix(1.0,starlit(air),atmo); }
	else{
		air=mix(atmo_col*atmo_col*0.4,mix(atmo_col,vec3(0.8),0.3)*0.7,hz)*day;
		float dusk=smoothstep(0.45,0.0,abs(e-0.05));
		air+=vec3(1.0,0.38,0.12)*dusk*hz*pow(max(dot(d,sun),0.0),3.0)*0.9;
		air+=vec3(1.0,0.9,0.7)*pow(max(dot(d,sun),0.0),60.0)*day*0.35;
	}
	c+=st; if(style>0){ air=pow(air,vec3(1.18))*0.96; air=omen(d,air); } // 地球でない星では、地平まで白く抜けず色が残る
	if(aurora*(1.0-day)>0.0) air+=curtains(d)*aurora*(1.0-day);
	air=mix(air,vec3(0.36,0.39,0.43)*day*(0.75+0.25*hz),overcast); // 雨雲に覆われた空
	vec2 lu=lune(d); c*=1.0-lu.y;
	COLOR=c*(1.0-atmo*max(day,0.45))+air*atmo; // 大気の底から見る夜空は、宇宙で見るより淡い
	COLOR+=lu.x*mix(vec3(0.95,0.93,0.86),vec3(0.20,0.21,0.22),smoothstep(-0.12,0.12,e))*mix(vec3(1.0,0.62,0.36),vec3(1.0),smoothstep(0.0,0.30,dot(d,up)))*(1.0-overcast); // 低い月は赤い
	COLOR=vivid(enc(COLOR))+(hash13(vec3(FRAGCOORD.xy,1.0))-0.5)/255.0; // 夜空のゆるい濃淡が、輪の形の段に見えないよう、ごくわずかに散らす
}
