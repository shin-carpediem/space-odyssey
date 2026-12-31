shader_type spatial;
render_mode cull_disabled;
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "screen.gdshaderinc"
#include "soil.gdshaderinc"
// 泥甲獣の肌。黒く湿った地肌に、その土地の土が乾いてひび割れた板をまとい、頭は磨り減った石の鋤
// 頂点の色 (creatures/beasts.py): R 乾いた泥の板 (1) か、まとわりついた濡れた泥 (.45 まで) / G 板なら剝がれる順番、地肌なら石の度合い B 奥まった陰
uniform vec4 skin:source_color; uniform vec4 vein:source_color; uniform float metres=21.0; uniform float wear=0.0;
uniform float shed=0.0; uniform float regrow=0.0; uniform float wet=0.0; uniform float quake=0.0; uniform float muck=1.0; // 剝がれた割合 / 1 なら落ちるのではなく、地肌から盛り上がって付く / 付いたばかりの泥の湿り
global uniform float game_time;
global uniform vec3 sky_up; global uniform vec3 air_sun; // 夜だけ、板の継ぎ目の奥を、かすかに光らせる
varying vec3 p; varying vec3 rn; varying float off;
void vertex(){
	p=vec3(UV,UV2.x); rn=NORMAL; off=0.0;
	if(COLOR.r>0.5) VERTEX+=NORMAL*quake*0.035*sin(game_time*46.0+COLOR.g*90.0); // 攻めの前に、板が震える
	if(COLOR.r>0.5&&shed>0.0){ // 板は一枚ずつ割れて外へ倒れ、地面に落ちて砕ける
		float t=clamp((shed*1.25-COLOR.g)*4.0,0.0,1.0); off=t;
		if(regrow>0.5) VERTEX-=NORMAL*0.10*t; else { vec3 o=normalize(vec3(p.x,0.12,p.z*0.25)); VERTEX+=o*0.55*t; VERTEX.y=max(VERTEX.y-2.6*t*t,0.03*fract(COLOR.g*37.0)); }
	}
}
void fragment(){
	if(off>0.97) discard;
	float dist=length(VERTEX); float near=smoothstep(130.0,15.0,dist); vec3 n=normalize(NORMAL)*(FRONT_FACING?1.0:-1.0); vec3 m=p*metres; vec4 g=earthen(m,rn);
	float big=soft(p*2.6), mid=soft(p*11.0+3.0); vec3 dry=dec(soil.rgb), em=vec3(0.0); vec3 c; float ro, h, spec=0.35;
	if(COLOR.r>0.5){ // 乾いた泥の板: 上の面は白く粉をふき、細かなひびが走り、割れ口は濃く湿っている
		float id=fract(COLOR.g*71.0); vec3 q=p*vec3(9.0,9.0,9.0)+id*40.0; float w=abs(soft(q)-0.5)*2.0; float cr=smoothstep(0.055,0.0,w)*smoothstep(0.35,0.6,big+0.1*id); float side=1.0-smoothstep(0.15,0.55,abs(dot(normalize(rn),normalize(vec3(p.x,p.y-0.35,(p.z-0.1)*0.35)))));
		c=dry*(1.30+0.7*id)*(0.55+0.95*g.g)*(0.8+0.5*mid); c=mix(c,vec3(dot(c,vec3(0.33)))*1.35+0.06,0.40*(1.0-side)); c*=1.0-0.65*cr; c*=mix(1.0,0.5,side); ro=0.98; h=g.g*0.20+mid*0.10-cr*0.25;
		float smear=muck*smoothstep(0.62,0.80,soft(p*vec3(5.0,2.2,5.0)+id*9.0)+smoothstep(1.0,0.55,p.y)*0.20); float damp=clamp(max(wet*1.4-0.4*mid,smear),0.0,1.0); c=mix(c,dry*0.17*(0.6+0.8*mid),damp); ro=mix(ro,0.14+0.2*mid,damp);
	}else{ // 地肌: 黒く湿った厚い皮。脚の下ほど泥がはねている
		float fold=abs(soft(p*vec3(8.0,20.0,8.0))-0.5)*2.0; float cr=smoothstep(0.14,0.0,fold); c=dec(skin.rgb)*(0.6+0.8*mid)*(1.0-0.45*cr); ro=0.55+0.25*mid; h=-cr*0.12+mid*0.05;
		float splash=smoothstep(0.55,0.05,p.y+(big-0.5)*0.7+(g.g-0.5)*0.25)*(1.0-COLOR.g); c=mix(c,dry*(0.35+0.8*g.g),splash*0.9); ro=mix(ro,0.95,splash); h+=splash*g.g*0.12;
		float thick=muck*max(smoothstep(0.06,0.20,COLOR.r),smoothstep(0.62,0.74,p.y+(big-0.5)*0.25)*(1.0-smoothstep(0.1,0.3,COLOR.g))); // 濡れた泥: 暗く、つやがあり、流れた跡のしわが寄る。縁から乾いて白くなる
		if(thick>0.004){ float run=vnoise(vec3(p.x*26.0,p.y*5.0+mid*2.0,p.z*26.0)); float drip=muck*max(smoothstep(0.42,0.60,run)*(1.0-smoothstep(0.45,0.85,abs(rn.y)))*smoothstep(0.25,0.50,vnoise(p*vec3(5.0,2.5,5.0)+13.0)),smoothstep(-0.15,-0.65,rn.y))*smoothstep(0.16,0.30,COLOR.r); float mro,mh; vec3 slick=sludge(m,g,max(drip,wet*0.8),mro,mh); // つやは、垂れの筋と先だけに残る。泥のない所では計算しない
		float crust=smoothstep(0.15,0.5,thick)*(1.0-smoothstep(0.5,0.9,thick)); c=mix(c,slick,thick); c=mix(c,dry*(0.7+0.6*g.g),crust*0.6); ro=mix(ro,mro,thick*(1.0-crust)); spec=mix(spec,0.35+0.35*drip,thick); h=mix(h,run*0.10+mh,thick); }
		float st=smoothstep(0.25,0.7,COLOR.g)*(1.0-0.9*thick); if(st>0.0){ // 石の鋤と爪: 大地の岩と同じ肌。先ほど磨り減って滑らか
			float worn=smoothstep(-1.72,-2.08,p.z+(mid-0.5)*0.35); float line=vnoise(vec3(p.x*46.0,p.y*10.0,p.z*2.2)); vec3 r=dec(stone.rgb)*(0.40+1.15*g.b)*(0.7+0.6*big); r=mix(r,dec(stone.rgb)*1.25*(0.75+0.45*line),worn); r=mix(r,dry*(0.3+0.8*g.g),smoothstep(0.5,0.75,big+0.2*g.g)*(1.0-worn)*0.8);
			float gouge=max(smoothstep(0.54,0.66,vnoise(vec3(p.x*24.0+big*3.0,p.z*1.1,2.0)))*smoothstep(0.28,0.48,vnoise(vec3(p.x*9.0,p.z*2.6,8.0))),0.7*smoothstep(0.60,0.70,vnoise(vec3(p.x*90.0+mid*2.0,p.z*3.0,5.0)))); r*=0.72+0.55*vnoise(p*vec3(150.0,150.0,40.0)); float strata=vnoise(vec3(p.x*0.8+mid,p.y*34.0+mid*2.5,p.z*0.8)); float flank=1.0-smoothstep(0.35,0.75,abs(rn.y)); // 縦に削れた溝、横から見える石の層、欠けた縁、こびりついた土
			r*=1.0-0.68*gouge; r*=mix(1.0,0.45+1.0*strata,flank); float lip=smoothstep(-1.88,-2.02,p.z+(vnoise(p*vec3(13.0,13.0,8.0))-0.5)*0.25); r=mix(r,dec(stone.rgb)*(0.9+0.9*vnoise(p*vec3(30.0,30.0,30.0))),lip*0.6); float cake=smoothstep(0.52,0.66,soft(p*vec3(7.0,7.0,3.0)+4.0)+0.12*g.g+smoothstep(-1.9,-1.4,p.z)*0.10); r=mix(r,dry*(0.35+0.9*g.g),cake*(1.0-0.7*lip)); float edge=gouge*0.30+(1.0-strata)*flank*0.22-cake*0.14;
			c=mix(c,r,st); ro=mix(ro,mix(0.95,0.58,worn),st); h=mix(h,(g.b*0.30)*(1.0-0.6*worn)-line*0.04*worn-edge,st); ro=mix(ro,0.95,cake*st); }
	}
	if(wear>0.0&&COLOR.r<0.5){ float w=abs(soft(p*4.0+11.0)-0.5)*2.0; float k=smoothstep(0.015+0.02*wear,0.0,w); em+=dec(vein.rgb)*k*(0.25+0.45*wear)*(0.85+0.15*sin(game_time*(1.5+wear))); c*=1.0-0.6*k; }
	if(COLOR.r<0.5) em+=dec(vein.rgb)*smoothstep(0.08,-0.12,dot(sky_up,air_sun))*0.13*smoothstep(0.35,0.8,COLOR.b)*smoothstep(0.35,0.6,p.y)*smoothstep(-1.12,-0.95,p.z)*smoothstep(0.3,0.6,mid); // 頭 (目のくぼみ) は除く
	c*=1.0-(COLOR.r>0.5?0.5:0.7)*COLOR.b;
	ALBEDO=enc(c/(1.0+0.5*dot(c,c))); EMISSION=enc(em); ROUGHNESS=ro; METALLIC=0.0; SPECULAR=spec; NORMAL=bump(n,VERTEX,h*near);
}
