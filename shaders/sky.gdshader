shader_type sky;
global uniform float game_time;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "air.gdshaderinc"
uniform vec3 neb_a; uniform vec3 neb_b; uniform float seed;
uniform float atmo; uniform vec3 atmo_col; uniform vec3 up=vec3(0,1,0); uniform vec3 sun=vec3(1,0,0); uniform float overcast=0.0; uniform float aurora=0.0;
uniform int style=0; // 地表の理屈 (alien.gdshaderinc) と対になる、星ごとの空の現象。番号は Themes.LOOK
float arc(float x,float w){ return smoothstep(w,0.0,abs(x)); }
vec3 omen(vec3 d,vec3 air,float day,out float bright){
	bright=0.0; float s=dot(d,sun); float a=acos(clamp(s,-1.0,1.0)); float hh=clamp(dot(d,up),0.0,1.0); float clear=smoothstep(0.02,0.22,hh);
	vec3 ex=normalize(cross(sun,vec3(0.31,0.8,0.52))), ey=cross(sun,ex); float an=atan(dot(d,ey),dot(d,ex)); vec3 zx=normalize(cross(up,vec3(0.31,0.8,0.52))), zy=cross(up,zx); vec2 z=vec2(dot(d,zx),dot(d,zy))/(hh+0.22); float t=game_time;
	if(style==1){ // 軌道に架かった一本の光の弧。日とは関わりなく、空を斜めに横切る
		vec3 ax=normalize(vec3(0.62,0.21,-0.76)); float lat=dot(d,ax)-0.16; air+=vec3(0.45,0.95,1.0)*(arc(lat,0.0035)*0.75+arc(lat,0.03)*0.07)*clear;
	}else if(style==2){ // 天を覆う六角の網を、信号が渡っていく
		vec2 q=z*3.2; const vec2 k=vec2(1.0,1.7320508); vec4 c=floor(vec4(q,q-vec2(0.5,1.0))/k.xyxy)+0.5; vec4 h=vec4(q-c.xy*k,q-(c.zw+0.5)*k); vec2 o=dot(h.xy,h.xy)<dot(h.zw,h.zw)?h.xy:h.zw; vec2 id=dot(h.xy,h.xy)<dot(h.zw,h.zw)?c.xy:c.zw+0.5; o=abs(o);
		float e=0.5-max(dot(o,k*0.5),o.x); float hot=pow(0.5+0.5*sin(t*0.7+hash13(vec3(id,1.0))*40.0),6.0); vec3 neon=mix(vec3(1.0,0.08,0.6),vec3(0.1,0.75,1.0),hash13(vec3(id,4.0)));
		air=air*vec3(0.42,0.30,0.55)+neon*(smoothstep(0.022,0.0,e)*(0.16+0.9*hot)+hot*0.07)*clear; air+=vec3(1.0,0.08,0.55)*pow(1.0-hh,9.0)*0.32;
	}else if(style==3){ // 昼も消えない天球儀: 金の大円と、刻まれた目盛り
		air*=0.72; for(int i=0;i<4;i++){ float fi=float(i); vec3 ax=normalize(vec3(sin(fi*2.4+0.4),0.55+0.4*cos(fi*1.7),cos(fi*2.4))); vec3 px=normalize(cross(ax,vec3(0.1,0.2,0.97))); float lat=dot(d,ax)-(i==3?0.38:0.0); float lon=atan(dot(d,cross(ax,px)),dot(d,px))/6.2832+t*0.0006*(fi-1.5);
			float tick=step(0.86,fract(lon*72.0))*step(abs(lat+0.007),0.007)+step(0.965,fract(lon*12.0))*step(abs(lat+0.014),0.014); float g=max(arc(lat,0.0045),tick*0.7)*clear; air=mix(air,vec3(0.95,0.56,0.13)*(0.25+0.75*day),g*0.9)+vec3(1.0,0.6,0.2)*arc(lat,0.03)*0.05*clear; }
		vec3 p=d*46.0; vec3 ip=floor(p); if(hash13(ip+5.0)>0.955) bright=smoothstep(0.16,0.0,length(fract(p)-0.5))*clear*0.8;
	}else if(style==4){ // 煙の層の向こうで、空より大きな歯車が回る
		float smoke=fbm(vec3(z*1.3,t*0.01)); air*=mix(vec3(0.55,0.44,0.34),vec3(1.0,0.9,0.72),smoke);
		for(int i=0;i<3;i++){ float fi=float(i); vec2 c=vec2(cos(fi*2.2+0.6),sin(fi*2.2+0.6))*(1.0+0.35*fi); float r=0.95-0.22*fi; vec2 q=z-c; float l=length(q); float b=atan(q.y,q.x)+t*0.02*(mod(fi,2.0)*2.0-1.0)/r; float n=floor(r*30.0);
			float g=smoothstep(0.012,-0.012,l-r-0.05*smoothstep(-0.3,0.3,sin(b*n)))*smoothstep(-0.012,0.012,l-r*0.80); g=max(g,smoothstep(0.012,-0.012,l-r*0.80)*step(l,r*0.81)*smoothstep(0.06,0.04,abs(sin(b*2.5))*l)); g=max(g,smoothstep(0.012,-0.012,l-r*0.2)); air*=1.0-g*clear*(0.85-0.15*fi)*(1.2-0.7*smoke); }
	}else if(style==6){ // 星ごと覆う骨組み。節に灯がともる
		air*=0.55; vec2 q=z*2.1; vec2 g=abs(fract(q)-0.5); vec2 id=floor(q); float beam=max(smoothstep(0.045,0.035,0.5-g.x),smoothstep(0.045,0.035,0.5-g.y)); float dia=abs(fract(q.x)-fract(q.y)); float brace=smoothstep(0.030,0.020,dia)*step(0.45,hash13(vec3(id,2.0))); float pane=step(0.80,hash13(vec3(id,6.0)));
		vec3 frame=vec3(0.035,0.04,0.05)*(0.4+day); air=mix(air,frame*1.7,pane*clear*0.72); air=mix(air,frame,max(beam,brace)*clear*0.92); vec2 n=abs(fract(q+0.5)-0.5); air+=vec3(1.0,0.42,0.1)*smoothstep(0.075,0.0,length(n))*(0.35+0.65*step(0.5,fract(t*0.2+hash13(vec3(floor(q+0.5),3.0)))))*clear*1.3;
	}else if(style==7){ // 空気の中の結晶が日を割る: 二重の虹の暈、横切る光の弧、幻の日
		air*=0.80; for(int i=0;i<3;i++){ float r=i==0?0.38:(i==1?0.80:1.32); float x=(a-r)/(i==0?0.075:0.11); if(x>0.0&&x<1.0) air+=(0.5+0.5*cos(6.2832*(x*0.85+vec3(0.0,-0.33,-0.67))))*sin(x*3.1416)*(i==0?0.42:0.24)*clear; }
		float he=dot(up,sun); air+=vec3(0.95,0.9,1.0)*arc(dot(d,up)-he,0.008)*0.42; float dogs=exp(-pow((a-0.43)*16.0,2.0))*arc(dot(d,up)-he,0.09); air+=vec3(1.0,0.85,1.0)*dogs*0.9; float shard=abs(sin(an*3.0)); air+=vec3(0.7,0.6,1.0)*smoothstep(0.035,0.0,shard)*smoothstep(1.4,0.2,a)*0.28;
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
void sky(){
	vec3 d=EYEDIR; vec3 c=vec3(0.0); vec3 st=vec3(0.0); float e=dot(up,sun); float day=smoothstep(-0.2,0.25,e);
	if(atmo*day<0.999){ // 星雲と星。昼の空の底では空の光に消えるので、調べない
		vec3 q=d*2.2+seed;
		float w=fbm(q); float n=fbm(q+w*1.8); float m=fbm(q*2.1+n*2.0+40.0);
		c=neb_a*pow(smoothstep(0.42,0.85,n),1.6)*0.9+neb_b*pow(smoothstep(0.45,0.85,m),2.0)*0.7;
		c*=smoothstep(0.75,0.3,fbm(q*3.0+9.0))+0.25;
		c*=0.55*mix(0.3,1.0,smoothstep(0.8,0.15,abs(d.y+0.3*sin(d.x*2.0+seed)))); // 星雲は空を横切る一本の帯に集まり、ほかは暗い
		float night=earthly*atmo*smoothstep(0.05,-0.2,dot(up,sun)); c*=1.0-night*(1.0-0.56*smoothstep(-0.02,0.18,dot(d,up))); // 地球の夜空の星雲は、色はそのままに半分の強さで。地平の近くは厚い空気に沈む
		vec3 p=d*170.0; vec3 ip=floor(p); float r=hash13(ip+3.0);
		if(r>0.9){ vec3 o=vec3(hash13(ip+7.0),hash13(ip+13.0),hash13(ip+29.0))*0.6+0.2;
			st=smoothstep(0.17+0.05*night,0.0,length(fract(p)-o))*pow((r-0.9)*10.0,4.0-1.2*night)*(1.3+3.7*night)*mix(vec3(1.0,0.8,0.6),vec3(0.7,0.85,1.0),hash13(ip+51.0)); }
	}
	c*=1.0-0.6*aurora*atmo; // オーロラの夜は、星雲をひかえる
	float hz=pow(1.0-clamp(dot(d,up),0.0,1.0),3.0);
	vec3 air;
	if(earthly>0.5){ air=earth_air(d); st*=mix(1.0,starlit(air),atmo); }
	else{
		air=mix(atmo_col*atmo_col*0.4,mix(atmo_col,vec3(0.8),0.3)*0.7,hz)*day;
		float dusk=smoothstep(0.45,0.0,abs(e-0.05));
		air+=vec3(1.0,0.38,0.12)*dusk*hz*pow(max(dot(d,sun),0.0),3.0)*0.9;
		air+=vec3(1.0,0.9,0.7)*pow(max(dot(d,sun),0.0),60.0)*day*0.35;
	}
	c+=st; float gleam=0.0; if(style>0){ air=pow(air,vec3(1.18))*0.96; air=omen(d,air,day,gleam); } // 地球でない星では、地平まで白く抜けず色が残る
	if(aurora*(1.0-day)>0.0) air+=curtains(d)*aurora*(1.0-day);
	air=mix(air,vec3(0.36,0.39,0.43)*day*(0.75+0.25*hz),overcast); // 雨雲に覆われた空
	COLOR=c*(1.0-atmo*max(day,0.45))+(air+gleam)*atmo; // 大気の底から見る夜空は、宇宙で見るより淡い
	COLOR=vivid(enc(COLOR));
}
