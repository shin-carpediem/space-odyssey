shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled,fog_disabled,shadows_disabled;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "haven.gdshaderinc"
// 守りの円。街の縁の地面を細い光が走り、つながると、薄い膜が縁から立ち上がって頂で閉じる。ふだんはほとんど透け、力の当たった所だけ、水面のような波紋と年輪のような線が浮かぶ
uniform float r=250.0; uniform float R=4000.0; uniform float base=4000.0; uniform float high=150.0; // 敷地の広さ / 星の半径 / 敷地の地面までの距離 / 頂の高さ
uniform float run=0.0; uniform float rise=0.0; uniform float seal=9.0; uniform float show=1.0; uniform float lum=1.0; // 円が走った割合 / 膜が立った割合 / 閉じてからの秒 / 消えるまでの残り / 空の明るさ
uniform vec3 tint=vec3(0.86,0.94,1.0); uniform vec3 tint2=vec3(0.6,0.8,1.0); uniform float odd=0.0; // odd: 地球のほかの星。色が流れ、等高の筋がゆっくり昇る
uniform float now=0.0; uniform int hit_n=0; uniform vec4 hit[8]; uniform float hit_p[8]; // 波紋: 当たった所 (m) と始まった時刻 / 強さ
uniform sampler2D brim; uniform float hilly=0.0; uniform float spin=0.0; // 縁の地面の高さの表 / 起伏に沿うか / 走り出しの向き (東から何周)
varying vec3 m; varying vec3 nn; varying float turn; varying float flat_;
void vertex(){ // 網は、半径1の半球と、縁の平らな輪。星の丸みに沿わせて広げる
	flat_=UV2.x; float q=length(VERTEX.xz); vec3 side=vec3(VERTEX.xz/max(q,1e-5),0.0).xzy; turn=UV.x; float lift=0.0;
	if(hilly>0.5){ bool hem=UV2.y<-5.0; if(!hem) q+=UV2.y*LIP/r; lift=brim_at(brim,spin+turn,hem?1:1+int(UV2.y))*pow(min(q,1.0),HEM)-(hem?16.0:0.0); if(flat_>0.001) lift=brim_at(brim,spin+turn,1+int(UV2.y)); } // すそを縁の地面に沿わせ、地面の下まで延ばす
	float th=2.0*asin(min(q*r/(2.0*R),1.0)); vec3 up=vec3(side.x*sin(th),cos(th),side.z*sin(th));
	float y=flat_>0.001?0.0:swell(min(q,1.0)); m=vec3(side.x*q*r,y*high,side.z*q*r);
	nn=normalize(vec3(side.x,0.0,side.z)*pow(min(q,1.0),SWELL-1.0)/r+vec3(0.0,pow(y,SWELL-1.0)/high,0.0)+vec3(0.0,1e-7,0.0)); NORMAL=nn;
	VERTEX=up*(base+m.y+lift+flat_*0.3)-vec3(0.0,base,0.0);
}
void fragment(){
	vec3 v=normalize(VERTEX); float dist=length(VERTEX);
	float px=dist*0.0012; // 一画素のおよその幅
	float ease=mix(0.22,1.0,smoothstep(3.0,60.0,dist)); // 縁のすぐそばでは光を抑える。目の前いっぱいの膜で、画面が白くならない
	float ahead=abs(turn)*2.0; if(ahead>run) discard; // 二つの光が左右へ走り、向こう側で出会う
	float tip=exp(-(run-ahead)*3.14159*r/22.0)*(1.0-smoothstep(0.96,1.0,run));
	vec3 c=tint; float a=0.0, shade=0.0;
	if(flat_>0.001){ // 地面の細い光の円
		float d=abs(length(m.xz)-r); float w=max(0.55,px*1.1);
		a=smoothstep(w,w*0.25,d)*0.85+exp(-d/3.0)*(0.16+0.5*tip); a*=mix(0.6,1.0,tip)*mix(0.5,1.0,lum);
		ALBEDO=enc(mix(c,vec3(1.0),0.5)); ALPHA=clamp(a*show*mix(0.35,1.0,ease),0.0,1.0);
	}else{
		float e=clamp(m.y/high,0.0,1.0); float el=asin(e)/1.5708; if(m.y>2.2+rise*high*1.02&&el>rise) discard;
		float f=1.0-abs(dot(normalize(NORMAL),v));
		float flow=vnoise(vec3(m.xz*0.011,m.y*0.02-now*0.10)); float fine=vnoise(vec3(m.xz*0.045,m.y*0.06+now*0.22));
		float film=(0.018+pow(f,3.2)*0.42)*(0.7+0.6*flow); // 正面はほとんど透け、縁ほど光を集める
		float foot=exp(-m.y/7.0)*0.20*ease+smoothstep(max(1.3,px*1.6),0.0,m.y)*(0.35+0.6*tip)*ease;
		float edge=rise<1.0?exp(-max(rise-el,0.0)*high*1.57/9.0)*0.75:0.0; // 昇っていく膜の先
		float shut=exp(-seal*2.4)*exp(-pow((acos(e)/1.5708-seal*1.7)*7.0,2.0))*0.55+exp(-seal*3.5)*smoothstep(0.35,0.0,acos(e))*0.5; // 頂で閉じた光が、縁へ降りていく
		float up_k=smoothstep(0.0,0.05,rise);
		if(odd>0.0){ // 突飛な星: 膜の色が帯になって流れ、等高の筋が昇る
			float s=m.y/high*9.0-now*0.35+(flow-0.5)*2.6; c=mix(tint,tint2,0.5+0.5*sin(m.y*0.022+flow*6.0+now*0.4));
			float l=abs(fract(s)-0.5); film+=odd*smoothstep(0.10,0.02,l)*0.16*(0.35+f)+odd*pow(f,2.0)*0.12;
		}
		a=(film+edge+shut)*up_k+foot;
		float ring=0.0, dip=0.0;
		for(int i=0;i<hit_n;i++){
			float t=now-hit[i].w, p=hit_p[i]; float life=0.9+2.0*p; if(t<0.0||t>life*2.2) continue;
			float d=distance(m,hit[i].xyz); float front=t*(55.0+70.0*p); float wide=26.0+110.0*p; if(d>front+2.0) continue;
			float k=exp(-t/life*1.6)*min(0.45+p,1.25); float back=front-d; float wave=6.0+20.0*p; // 強い力ほど、波が広く、ゆっくり残る
			float bend=(vnoise(vec3(m.xz*0.05,m.y*0.05)+hit[i].xyz)-0.5)*wave*0.9;
			float s=sin((back+bend*0.35)/wave*6.2832); float body=exp(-back/wide)*k;
			ring+=max(s,0.0)*max(s,0.0)*body; dip+=max(-s,0.0)*body*0.6;
			float g=(d+bend)/(wave*0.42); float id=floor(g); float w=max(0.10,px/(wave*0.42)); // 年輪: 間のそろわない細い線
			float line=smoothstep(w,w*0.2,abs(fract(g)-0.5-(hash13(vec3(id,3.0,9.0))-0.5)*0.5))*(0.35+0.65*hash13(vec3(id,7.0,1.0)));
			ring+=line*k*0.55*exp(-d/(22.0+130.0*p)); ring+=exp(-d/(5.0+16.0*p))*exp(-t*3.5)*0.8*min(p+0.4,1.0);
		}
		ring=(1.0-exp(-ring*1.2))*ease; dip*=ease; shade=clamp(dip*1.1,0.0,0.45); // 波の谷は、空気がゆがんだように少し暗く沈む
		c=mix(c,vec3(1.0),clamp(ring*0.5+foot*0.5+edge*0.5,0.0,0.75)); c*=mix(1.0,0.90+0.2*fine,0.6);
		a*=mix(0.55,1.0,lum); a+=ring*0.9; // 波紋は、夜でも昼の空でも同じように見える
		float total=clamp(a+shade,0.0,0.92); c=mix(c,tint*vec3(0.16,0.22,0.30),shade/max(a+shade,1e-3));
		float quiet=show+(fine-0.5)*0.5*(1.0-show); // 消えるときは、むらのままに薄れる
		ALBEDO=enc(c*mix(0.75,1.0,lum)); ALPHA=total*smoothstep(0.0,0.9,quiet)*smoothstep(0.4,5.0,dist); // 通り抜けるとき、目の前が白くならない
	}
}
