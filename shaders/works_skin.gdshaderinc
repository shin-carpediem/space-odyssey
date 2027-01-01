// パムッカレの丘の中の、壁の板と床の鉄板。岩の面 (works_rock.gdshader) と、折り板に映る部屋 (sheet.gdshader) が、同じ物を描く。noise.gdshaderinc の後に読む。soft: 継ぎ目をぼかす幅 (m)
const vec2 DEN=vec2(2.0,-39.0); // 折り板のいる広間のまん中
// 角ばって割れた石のふち。直線だけでできた、でこぼこ 0〜1
float chip(vec3 p){ p+=(vec3(vnoise(p*0.7),vnoise(p*0.7+31.0),0.5)-0.5)*2.6; return (abs(fract(dot(p,vec3(0.9,0.5,0.4))*0.8)-0.5)+abs(fract(dot(p,vec3(-0.5,0.8,0.6))*1.35+0.3)-0.5)+abs(fract(dot(p,vec3(0.3,-0.6,0.9))*2.1+0.6)-0.5)*0.6)/1.3; }
float fbm3(vec3 p){ return (vnoise(p)*0.5+vnoise(p*2.03+17.1)*0.25+vnoise(p*4.12+51.8)*0.125)*1.107; } // fbm の、粗い三段だけ
// 石灰のかぶり方。機械に置き換わる度合い m が、これを超えた所に板が出る。欠けは、境のそばでだけ数える
float crust(vec3 p,float m){ float a=vnoise(p*0.13+11.0)*0.70+vnoise(p*0.55)*0.19; return m>a+0.13||m<a-0.05?a+0.055:a+chip(p)*0.11; }
// 継ぎはぎの板。h: 高さ、shine: 光り方
vec3 works_plate(vec2 q,vec3 p,float f,float near,float soft,out float h,out float shine){
	vec2 e=q/vec2(3.6,2.3); e.x+=0.5*mod(floor(e.y),2.0); vec2 id=floor(e), d=(0.5-abs(fract(e)-0.5))*vec2(3.6,2.3); float kind=hash13(vec3(id,3.0)), edge=min(d.x,d.y), gap=smoothstep(0.045+soft,0.015,edge)*0.045/(0.045+soft*0.6);
	vec2 s=abs(fract(q/0.32)-0.5)*0.32; float rivet=max(smoothstep(0.055,0.035,length(vec2(d.x-0.16,s.y))),smoothstep(0.055,0.035,length(vec2(s.x,d.y-0.16))))*step(0.10,edge)*step(soft,0.05);
	vec3 k=kind<0.45?vec3(0.200,0.122,0.046):kind<0.75?vec3(0.072,0.068,0.066):vec3(0.150,0.078,0.042); float old=smoothstep(0.52,0.78,fbm3(p*0.8+3.0)*0.85+0.12*(1.0-smoothstep(0.0,0.5,edge))); float drip=smoothstep(0.5,0.75,vnoise(vec3(q.x*3.0,q.y*0.3,7.0)));
	k*=(0.65+0.6*vnoise(p*5.0))*(1.0+0.5*rivet*near); k=mix(k,vec3(0.060,0.135,0.108)*(0.6+0.7*f),old*(kind<0.72&&kind>=0.45?0.25:0.85)); k=mix(k,vec3(0.03,0.022,0.016),drip*0.6); k*=1.0-0.85*gap;
	h=rivet*0.02-gap*0.03; shine=(1.0-old)*(1.0-gap)*(1.0-0.7*drip)*(kind<0.45?1.0:0.6); return k; }
// 折り板が倒れてきた跡 [まん中 x z, 向き, 深さ]。ふちの形に、床がへこんで、すれて光る
const vec4 SCAR[5]={vec4(2.0,-45.6,0.05,1.0),vec4(-3.4,-38.2,1.15,0.8),vec4(6.6,-36.0,-0.62,0.9),vec4(1.4,-33.0,2.2,0.6),vec4(-1.2,-43.0,0.5,0.55)};
// 床: すり減った鉄板。広間のまん中には、大きな歯車が、面をそろえて埋もれている。白い石灰が、ところどころにかぶさる。on: 板の出ている度合い
vec3 works_floor(vec3 p,float f,float near,float soft,out float h,out float shine,out float on){
	vec2 o=p.xz-DEN; float r=length(o), den=smoothstep(17.0,15.0,r), w=0.02+soft, g=vnoise(p*0.45+4.0), g2=vnoise(p*2.3);
	vec2 q=p.xz/vec2(2.6,1.9); q.x+=0.5*mod(floor(q.y),2.0); vec2 d=(0.5-abs(fract(q)-0.5))*vec2(2.6,1.9); float one=hash13(vec3(floor(q),8.0)), edge=min(d.x,d.y), gap=smoothstep(0.03+soft,0.008,edge)*0.03/(0.03+soft*0.5);
	float rivet=smoothstep(0.065,0.045,length(d-0.17))*step(soft,0.05);
	vec3 k=mix(vec3(0.088,0.080,0.074),vec3(0.125,0.092,0.068),step(0.6,one))*(0.75+0.5*one); float rub=smoothstep(0.35,0.75,g*0.6+g2*0.5), brass=0.0; h=(one-0.5)*0.02-gap*0.03+rivet*0.012;
	vec2 tr=vec2(p.x+p.z,p.x-p.z)/0.17; float tread=smoothstep(0.30,0.18,length((fract(tr)-0.5)*vec2(1.0,2.2)))*near*step(one,0.55)*(1.0-rub); h+=tread*0.006; // すべり止めの粒。すり減った所にはない
	// 埋もれた歯車: 歯のある輪、六本の腕、軸のふた
	float u=atan(o.y,o.x), tip=9.0+0.55*clamp(cos(u*34.0)*2.6,-1.0,1.0), rim=smoothstep(-w,w,tip-r)*smoothstep(-w,w,r-6.9), arm=(abs(fract(u*6.0/6.2831853)-0.5))*6.2831853/6.0*r; arm=smoothstep(w,-w,abs(arm)-0.62-0.05*r)*step(r,7.0); float hub=smoothstep(w,-w,r-2.1), cogs=max(max(rim,arm),hub)*den;
	float line=max(max(smoothstep(0.07+w,0.02,abs(tip-r)),smoothstep(0.06+w,0.02,abs(r-6.9))*(1.0-arm)),max(smoothstep(0.07+w,0.02,abs(r-2.1)),smoothstep(0.05+w,0.015,abs(r-1.15))*0.7))*den*0.06/(0.06+soft*0.4);
	k=mix(k*(1.0-0.8*gap),vec3(0.195,0.128,0.052)*(0.7+0.6*g2),cogs); h=mix(h,0.012,cogs)-line*0.05; brass=cogs; k*=(1.0-0.85*line)*(1.0+0.6*rivet*(1.0-cogs))*mix(1.0,0.70+0.36*f+0.24*vnoise(vec3((p.x+p.z*0.4)*2.0,(p.z-p.x*0.4)*46.0,one*9.0)),near);
	k=mix(k,vec3(0.110,0.050,0.026)*(0.6+0.8*f),smoothstep(0.52,0.72,vnoise(p*0.9+21.0)*0.7+g2*0.3)*(0.75-0.5*brass)); k*=1.0+0.75*rub*(1.0-gap); k=mix(k,vec3(0.022,0.017,0.013),smoothstep(0.62,0.8,vnoise(p*0.62+33.0))*0.65); // 錆、すれ、油
	float scar=0.0, hit=0.0; if(den>0.0) for(int i=0;i<5;i++){ vec2 c=o+DEN-SCAR[i].xy; float a=SCAR[i].z, sn=sin(a), cs=cos(a); c=vec2(c.x*cs-c.y*sn,c.x*sn+c.y*cs); vec2 b=abs(c)-vec2(2.0,4.3); float sd=max(b.x,b.y); if(sd>0.12+soft) continue; float torn=0.55+0.45*step(0.38,vnoise(vec3(c*1.4,float(i)))); scar=max(scar,smoothstep(0.075+soft,0.015,abs(sd+0.03*(g2-0.5)))*torn*SCAR[i].w); hit=max(hit,step(sd,0.0)*smoothstep(0.55,0.75,vnoise(vec3(c.x*26.0,c.y*0.5,float(i))))*SCAR[i].w); }
	h-=scar*0.035; k=mix(k,vec3(0.30,0.24,0.16),max(scar*0.65,hit*0.16)); k*=1.0-0.45*smoothstep(0.5,1.0,scar);
	float bare=mix(0.44,0.66,den)-0.16*smoothstep(11.0,15.5,r)*den+0.25*cogs*den*step(r,9.7), dust=crust(vec3(p.x,3.0,p.z)*1.5,bare)+0.05*(g2-0.5); on=smoothstep(-0.012-soft*0.1,0.012+soft*0.1,bare-dust); on=max(on,min(1.0,scar*1.5)*den); k*=1.0-0.5*smoothstep(0.05,0.0,mix(0.44,0.66,den)+0.25*cogs-dust)*(1.0-scar);
	shine=(0.25+0.75*rub)*(1.0-gap)*(1.0-line)+0.4*max(scar,hit); return k; }
// 丘の中に太陽は届かない。太陽の分は何も数えないので、もう一度重ねて描く時の手間が省ける。技の灯りは、ふつうに当たる
void light(){ if(!LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT+=max(dot(NORMAL,LIGHT),0.0)*ATTENUATION*LIGHT_COLOR/PI; }
