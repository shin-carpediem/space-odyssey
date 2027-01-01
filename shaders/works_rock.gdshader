shader_type spatial;
render_mode specular_disabled,cull_back,fog_disabled,ambient_light_disabled;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "works.gdshaderinc"
#include "works_skin.gdshaderinc"
// パムッカレの丘の中の岩。白い石灰の壁が、奥ほど、鋲で継いだ真鍮と鉄の板に置き換わっていく。明かりは点ごとに焼き付けてある (world/pamukkale.py)
global uniform vec3 sky_col; global uniform float game_time;
uniform float turn=0.0; // 大歯車の回った角。灯りをさえぎる影が、壁を回る
uniform float raw=0.0; // 技で欠けた割れ口なら 1。焼き付けた明かりがないので、灯りをその場で数える (breakage.gd)
uniform float away=0.0; // 丘の外から見ている間は 1。入口からは通路の途中までしか見えないので、その奥を描かない
varying vec3 p; varying vec3 n; varying vec4 lit; varying float machine;
void vertex(){ p=(works_to*MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; n=normalize(mat3(works_to)*mat3(MODEL_MATRIX)*NORMAL); if(works_to[3][3]<0.5||(away>0.5&&(p.x<24.0||p.y<-4.0))) VERTEX=vec3(0.0); lit=vec4(COLOR.rgb*COLOR.rgb*4.0,COLOR.a); machine=UV.y*(1.0-raw); }
// 灯りから見て、大歯車にさえぎられる度合い
float wheel(vec3 q){
	vec3 l=LAMP[SUN].xyz; if(q.x>WHEEL.x-1.5) return 0.0; vec2 d=(l+(q-l)*((WHEEL.x-l.x)/(q.x-l.x))).yz-WHEEL.yz; float r=length(d), u=atan(d.y,-d.x)+turn, w=0.12+0.012*length(q-l);
	float rim=smoothstep(-w,w,20.0+1.1*clamp(cos(u*40.0)*2.2,-1.0,1.0)-r)*smoothstep(-w,w,r-15.6); float s=abs(fract(u*6.0/6.2831853+0.5)-0.5)*6.2831853/6.0*r;
	return max(max(rim,smoothstep(w,-w,r-4.2)),smoothstep(w,-w,s-1.25)*step(r,17.0)); }
float seam(float x,float w){ return smoothstep(w,w*0.3,0.5-abs(fract(x)-0.5)); }
void fragment(){
	vec3 m=normalize(n), a=abs(m); float dist=length(VERTEX), near=smoothstep(40.0,5.0,dist), mid=smoothstep(110.0,25.0,dist); float lvl=smoothstep(0.58,0.86,a.y); vec2 q=a.x>a.z?p.zy:p.xy; // でこぼこは、向きの境でも途切れさせない。途切れると、境が点線になって見える
	// 床と板を先に見て、すっかり覆われた所では、下の石灰を数えない
	float f=vnoise(p*9.0), base=lvl*smoothstep(-19.2,-19.6,p.y)*step(-20.7,p.y)*step(0.0,m.y)*(1.0-raw), fh=0.0, fs=0.0, on=0.0; vec3 metal=vec3(0.0); if(base>0.0){ metal=works_floor(p,f,near,dist*0.0016,fh,fs,on); on*=base; }
	float over=machine>0.02?machine-crust(p,machine):-1.0; vec3 c=vec3(0.1); float h=0.0;
	// 流れて固まった石灰: 縦のひだと、古い湯の跡の帯
	if(on<1.0&&over<0.16){ float g=fbm3(p*0.35), fold=mix(vnoise(vec3(p.x*1.5,p.y*0.13,p.z*1.5))*0.6+vnoise(vec3(p.x*4.2,p.y*0.3,p.z*4.2))*0.4,vnoise(p*0.8),lvl), ff=near>0.0?vnoise(p*37.0):0.5;
	c=vec3(0.70,0.675,0.615)*mix(0.72,1.10,g)*mix(0.70,1.12,fold)*mix(1.0,0.88+0.24*f,mid); h=(fold*0.09+f*0.014)*mid+ff*0.003*near;
	float line=(1.0-lvl)*smoothstep(0.55,0.8,vnoise(vec3(g*3.0,p.y*1.1,2.0)))*0.35; c=mix(c,vec3(0.50,0.36,0.20),line*mid); }
	float ro=0.8, shine=0.0;
	// 岩の下から出た、金物の板。岩の厚みの分だけ奥にあり、欠けたふちの割れ口が見えて、板には岩の影が落ちる
	vec3 cam=(works_to*vec4(CAMERA_POSITION_WORLD,1.0)).xyz; float plate=smoothstep(-0.006,0.006,over); float close=smoothstep(38.0,18.0,dist);
	if(over>-0.03&&over<0.0) { float lip=smoothstep(-0.03,0.0,over); c*=1.0+0.22*lip*mid; h-=lip*lip*0.07*mid; }
	if(plate>0.0){
		vec3 way=normalize(p-cam); way=(way-m*dot(way,m))/max(-dot(way,m),0.6)*0.15*close; vec3 deep=p+way; float side=0.0, shade=0.0;
		if(over<0.16&&close>0.0){ for(int i=4;i>0;i--) if(crust(p+way*float(i)*0.25,machine)>machine) side=float(i)*0.25; // 視線が、板に着く前に、岩の割れ口に当たる深さ
			shade=(1.0-smoothstep(0.0,0.045,machine-crust(deep,machine)))*0.65+0.5*smoothstep(-0.03,0.02,crust(deep+vec3(0.0,0.34,0.0),machine)-machine); }
		float ph, ps; vec3 k=works_plate(q+(a.x>a.z?way.zy:way.xy),deep,f,near,0.0,ph,ps); k*=1.0-min(shade,0.85)*close; k*=1.0-0.5*(1.0-close)*smoothstep(0.05,0.0,over);
		if(side>0.0){ k=c*mix(0.62,0.26,side)*(0.75+0.5*chip(p*3.1)); ph=0.0; ps=0.0; }
		c=mix(c,k,plate); h=mix(h,ph*smoothstep(0.0,0.08,abs(a.x-a.z))-0.05*(1.0-close),plate); shine=plate*ps*(1.0-shade); }
	// 床: 石灰の下から出た、すり減った鉄板と、埋もれた歯車
	if(base>0.0){ float crack=fissure(p.xz*0.42)*mid; c=mix(c*(1.0-0.10*smoothstep(0.0,0.5,on)),metal,on); h=mix(h,fh*mid,on)-crack*0.05; c*=1.0-0.75*crack; shine=on*fs*(1.0-crack)*0.8; }
	// 街の道は、すり減った石畳
	float town=lvl*smoothstep(21.6,22.4,p.x-0.008*(p.z-14.0)*(p.z-14.0))*step(-14.6,p.y)*step(-14.0,p.z)*step(0.0,m.y)*(1.0-raw);
	if(town>0.0){ vec2 e=p.xz/vec2(0.62,0.40); e.x+=0.5*mod(floor(e.y),2.0); vec2 d=(0.5-abs(fract(e)-0.5))*vec2(0.62,0.40); float gap=smoothstep(0.035,0.008,min(d.x,d.y))*mid, one=hash13(vec3(floor(e),5.0)); c=mix(c,vec3(0.110,0.092,0.080)*(0.7+0.6*one)*(0.8+0.4*f)*(1.0-0.7*gap),town); h=mix(h,(one*0.012-gap*0.02+f*0.004)*mid,town); shine=town*0.35*(1.0-gap); }
	vec3 street=town>0.0?works_street(p,m)*town:vec3(0.0);
	NORMAL=bump(NORMAL,VERTEX,h); vec3 bn=normalize(mat3(works_to)*mat3(INV_VIEW_MATRIX)*NORMAL), v=normalize(cam-p);
	float turnlight=mix(1.0,clamp(0.62+0.75*dot(bn-m,normalize(vec3(0.2,1.0,0.1)))+0.38,0.35,1.5),mid); // 焼き付けた明かりに、細かなでこぼこの陰影を足す
	vec3 back=GLOW[SUN]*UV.x*UV.x*4.0*(1.0-0.93*wheel(p))*(1.0-raw); vec3 l=(lit.rgb*(1.0-raw)+back)*turnlight*(1.0-0.45*town)+street+raw*works_light(p,bn)+vec3(0.012,0.011,0.011)+sky_col*lit.a*1.1*(1.0-raw);
	l/=1.0+0.28*max(l.r,max(l.g,l.b)); // 灯りの真下でも、白く飛ばない
	vec3 e=c*l; if(shine>0.0) e+=c*works_mirror(p,reflect(-v,bn),0.55)*shine*1.3*min(dot(l,vec3(0.5))+0.2,1.0);
	// 湯気でかすむ、遠くの明るさ
	float hz=1.0-exp(-max(dist-8.0,0.0)*0.0075); e=mix(e,vec3(0.17,0.125,0.085)*step(0.02,machine),hz*step(0.02,machine));
	ALBEDO=enc(c)*0.2; EMISSION=enc(e); ROUGHNESS=ro; SPECULAR=0.2; METALLIC=0.0;
}
