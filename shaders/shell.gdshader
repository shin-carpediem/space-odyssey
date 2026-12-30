shader_type spatial;
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "fog.gdshaderinc"
// 岩の切り株の上に浮く、白い殻の塔。一つの形の中の材質を、頂点の色の赤で見分け、緑と青で軸のまわりの向きを知る (Themes.dye): 0 地層の岩 / 0.27〜0.48 岩の口の中 (大きいほど奥) / 0.5 青い光 / 1 白い殻。塔ひとつを一度に描ける
varying vec3 p; varying vec3 n; varying float id; varying float part; varying vec2 cap; varying vec2 way;
void vertex(){ p=VERTEX; n=NORMAL; id=float(INSTANCE_ID); part=COLOR.r; way=COLOR.gb-0.5; cap=vec2(UV.x-(NORMAL.y>0.0?0.25:0.75),UV.y-0.75)*4.0; } // cap: 筒のふたの、中心からの位置
float two(vec3 q){ return vnoise(q)*0.64+vnoise(q*2.7+17.1)*0.33; } // 二段だけの雑音。塔は小さくたくさん写るので、一画素の計算を軽くする
void fragment(){
	float dist=length(VERTEX); float mid=smoothstep(350.0,50.0,dist); float near=smoothstep(60.0,8.0,dist); float day=clamp(length(haze_col)*1.3,0.0,1.0);
	float round_=atan(way.y,way.x)*2.2281692; // まわりを 14 に分けた番号
	vec3 blue=vec3(0.05,0.5,0.9); vec3 c; vec3 em=vec3(0.0); float h=0.0; float ro=0.9; float lid=step(0.6,abs(n.y)); float g=two(p*0.3+id);
	if(part>0.26&&part<0.49){ // 岩の口の中。奥ほど、脇からもれる光を受ける
		float in_=clamp((part-0.27)/0.2,0.0,1.0); float f=fbm(p*2.6); c=vec3(0.10,0.030,0.014)*mix(0.5,1.3,f); em=blue*in_*in_*mix(1.1,0.55,day)*mix(0.5,1.2,f); h=f*0.08*mid;
	}else if(part<0.26){ // 裾の岩: 水平の地層。塔の影になる上の面には、底の光が淡く落ちる
		float y=p.y+(g-0.5)*2.4; float f=mid>0.0?fbm(p*1.9):vnoise(p*1.9); float vein=vnoise(vec3(y*3.4,7.0,1.0)); c=mix(vec3(0.16,0.042,0.018),vec3(0.42,0.145,0.06),smoothstep(0.25,0.75,vnoise(vec3(y*1.1,3.0,id))*0.6+vein*0.4))*mix(0.6,1.3,f); if(near>0.0) c*=mix(1.0,0.75+0.5*vnoise(p*17.0),near);
		h=(f*0.10+vein*0.08)*mid; float pool=lid*step(0.0,n.y)*smoothstep(1.05,0.1,length(cap)); em=blue*pool*mix(0.5,0.16,day); c*=1.0-0.35*pool;
	}else if(part<0.75){ c=vec3(0.02,0.1,0.14); em=blue*mix(3.0,1.5,day)*(0.8+0.2*sin(p.y*0.8+id)); ro=0.3;
	}else{ // 白い殻: 継ぎ目のない曲面に、細い光の割れ目と、まれに大きな開口
		c=vec3(0.62,0.61,0.60)*mix(0.86,1.08,g)*(1.0-0.25*smoothstep(0.5,0.8,vnoise(vec3(p.x*0.9,p.y*0.10,p.z*0.9)))); ro=0.38; // 殻は、ずれて重なる大きな板でできている。板ごとに向きと明るさがわずかに違い、継ぎ目は細く割れ、近くでは板の中にも浅い割れ目が走る
		vec3 fn=normalize(cross(dFdx(p),dFdy(p))); if(dot(fn,n)<0.0) fn=-fn; float fine=max(length(fwidth(p)),0.004); float fade=mid*(1.0-lid); // fine: 一画素の幅。継ぎ目が画素より細いと点々になるので、幅を画素に合わせ、凹みは近くだけに付ける
		if(fade>0.0){
			vec2 s=vec2(dot(p,normalize(vec3(fn.z+1e-5,0.0,-fn.x))),p.y)+vec2(g-0.5,0.5-g)*1.3; vec2 plate=s/vec2(6.4,4.2); plate.x+=hash13(vec3(floor(plate.y),id,3.0)); vec2 e=(0.5-abs(fract(plate)-0.5))*vec2(6.4,4.2); float tone=hash13(vec3(floor(plate),id+7.0)), edge=min(e.x,e.y);
			float seam=smoothstep(max(0.09,fine*2.0),min(0.02,fine),edge)*min(1.0,0.07/fine)*step(0.18,fract(tone*37.0)); // 板のふちは、すり減って暗い
			c*=mix(1.0,(0.80+0.30*tone)*(1.0+(fract(tone*91.0)-0.5)*(fract(plate.x)-0.5)*0.35)*(1.0-0.55*seam)*(1.0-0.16*smoothstep(0.55,0.08,edge)),fade); h-=seam*0.07*fade*smoothstep(0.07,0.025,fine);
			if(near>0.0){ vec2 v=s/vec2(1.9,2.7); v.x+=0.5*mod(floor(v.y),2.0); vec2 ve=(0.5-abs(fract(v)-0.5))*vec2(1.9,2.7); float vein=smoothstep(max(0.035,fine*2.0),0.0,min(ve.x,ve.y))*min(1.0,0.03/fine)*step(0.55,hash13(vec3(floor(v),id+17.0)))*near; c*=(1.0-0.30*vein*fade)*mix(1.0,0.93+0.14*vnoise(p*9.0),near*fade); h-=vein*0.02*fade; }
		}
		float dust=smoothstep(5.5,0.0,p.y+(g-0.5)*5.0); c=mix(c,vec3(0.36,0.13,0.055),dust*0.75); // 地面に建つ物は、裾から赤い砂に染まって岩へつながる
		c*=mix(0.5,1.0,mid)*(1.0-0.88*(1.0-mid)*(1.0-lid)*smoothstep(0.22,0.46,cap.y*0.25+0.75)); // 塔の底ほど暗く落とし、岩との間のすき間を際立たせる。遠くで日を受けると真っ白に飛び、塔どうしの境が消えるので、落ち着かせる
		float wide=length(vec2(length(dFdx(p.xz)),length(dFdy(p.xz))))/max(length(vec2(dFdx(round_),dFdy(round_))),1e-5); wide=clamp(wide,0.6,8.0);
		float col=floor(round_); float y=p.y/13.0+hash13(vec3(col,id,1.0)); float row=floor(y); float a=hash13(vec3(col,row,id+2.0)), b=hash13(vec3(col,row,id+5.0)); vec2 f=vec2((fract(round_)-0.5)*wide,fract(y)*13.0); float px=max(dist*0.0011,0.02);
		float len=mix(4.0,11.0,b); float slit=step(0.60,a)*smoothstep(0.15+px,0.15-px*0.5,abs(f.x))*smoothstep(1.0,1.3,f.y)*smoothstep(len,len-0.4,f.y)*min(1.0,0.6/px);
		vec2 o=vec2(abs(f.x)-wide*0.40+0.7,abs(f.y-6.0)-2.6); float sd=length(max(o,0.0))+min(max(o.x,o.y),0.0)-0.7; float gape=step(a,0.045)*smoothstep(px,-px,sd); float lip=step(a,0.045)*smoothstep(0.35,0.0,abs(sd-0.15))*mid;
		slit*=1.0-lid; gape*=1.0-lid; lip*=1.0-lid; c*=1.0-0.35*lip; c=mix(c,vec3(0.02,0.05,0.07),max(slit,gape)); h-=(slit*0.1+gape*0.3)*mid;
		em=blue*slit*mix(3.2,0.9,day)+mix(blue,vec3(0.9,0.55,0.25),step(0.5,b))*gape*smoothstep(-2.6,2.6,f.y-6.0)*mix(1.6,0.35,day);
		float under=lid*step(n.y,0.0); float r=length(cap); c*=1.0-0.5*under; em+=under*blue*(smoothstep(0.10,0.0,abs(r-0.62))*mix(3.0,1.7,day)+smoothstep(1.0,0.2,r)*mix(0.35,0.16,day)); // 塔の底: 青い輪が光る
	}
	ALBEDO=enc(c); EMISSION=enc(em); ROUGHNESS=ro; SPECULAR=0.35; if(h!=0.0) NORMAL=bump(NORMAL,VERTEX,h);
}
