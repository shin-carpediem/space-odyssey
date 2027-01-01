shader_type spatial;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
// ハロン湾の、切り立った石灰岩と、根もとの洞窟。COLOR: 岩か木々の色と、木の茂り (0.5 より上) か入口からの奥行き (0.5 より下) (world/halong.py)
global uniform vec3 sky_up; global uniform vec3 air_sun; global uniform vec3 haze_col; global uniform float haze_density;
#include "lumen.gdshaderinc"
#ifdef REBIRTH
#include "rebirth.gdshaderinc"
#endif
uniform vec3 base:source_color=vec3(0.46,0.44,0.40); uniform bool vivid=false; uniform float fresh=0.0; // かけらの色 / 色を頂点から取る / 割れ口
varying vec3 p; varying vec3 n;
// 入口から差す、空の明るさ。奥で真っ暗になる
vec3 dusk(vec3 q,vec3 nn,float deep){ vec3 sky=mix(vec3(0.06,0.09,0.15),vec3(0.52,0.58,0.64),smoothstep(-0.14,0.25,dot(air_sun,sky_up))); return sky*(0.35+0.8*max(dot(nn,normalize(vec3(-0.72,0.25,0.69))),0.0))*exp(-deep*0.10)*3.4*smoothstep(34.0,16.0,deep); }
// 闇の中では、岩は形の線だけになる。足もとから灯りの輪がゆっくり広がり、数歩先までは、いつも線が見える。q: 節の座標
vec3 ribs(vec3 q,vec3 nn,float deep,float dist){
	float on=smoothstep(17.0,26.0,deep); if(on<=0.0||feet.w<=0.0) return vec3(0.0); float d=distance(q,feet.xyz), ring=fract(TIME*0.16)*feet.w*1.3, px=max(length(dFdx(q)),length(dFdy(q)));
	float lit=max(smoothstep(feet.w,feet.w*0.25,d)*0.55,exp(-max(ring-d,0.0)*0.55)*smoothstep(ring+0.5,ring-0.2,d)*(1.0-ring/(feet.w*1.3))); vec3 m=q+(vec3(vnoise(q*0.5),vnoise(q*0.5+7.0),vnoise(q*0.5+13.0))-0.5)*1.5;
	float e=ln(fract(m.y*1.05)-0.5,0.020,px*1.05)*smoothstep(0.97,0.75,abs(nn.y)); e=max(e,ln(fract((m.x+m.z*0.6)*0.55)-0.5,0.012,px*0.6)*smoothstep(0.5,0.9,abs(nn.y)));
	vec3 tint=mix(PINK,CYAN,smoothstep(0.60,0.72,vnoise(q*0.21+3.0))); return on*lit*(tint*e*0.95+tint*(0.008+0.030*vnoise(q*1.7))+PINK*0.35*exp(-abs(d-ring)*4.0)*step(0.5,nn.y)); }
void vertex(){
#ifdef REBIRTH
	re_p=VERTEX;
#endif
	p=VERTEX; n=NORMAL; }
void fragment(){
#ifdef REBIRTH
	vec3 re=re_stage(re_one,re_p,length(VERTEX)); if(re.x<0.0) discard;
#endif
	float dist=length(VERTEX), near=smoothstep(60.0,8.0,dist), close=smoothstep(14.0,3.0,dist), leaf=vivid&&fresh<0.5?smoothstep(0.67,0.83,COLOR.a):0.0, deep=vivid&&fresh<0.5?max(0.498-COLOR.a,0.0)*128.0:0.0, k=smoothstep(1.0,7.0,deep);
	float f=fbm(p*2.4), ff=near>0.0?vnoise(p*9.0):0.5, fine=close>0.0?vnoise(p*37.0):0.5, run=vnoise(vec3(p.x*0.9,p.y*0.09,p.z*0.9)+f*0.6); float wall=(1.0-leaf)*smoothstep(0.9,0.6,abs(n.y)), rill=near>0.0?1.0-abs(vnoise(vec3(p.x*2.6,p.y*0.30,p.z*2.6)+ff*0.35)*2.0-1.0):0.0, pit=close>0.0?smoothstep(0.62,0.80,vnoise(p*6.3+4.0)):0.0;
	rill*=rill*rill*rill*near*wall; float h=f*0.16+ff*0.04*near+fine*0.008*close-rill*0.10-pit*0.05*close*(1.0-leaf); // 雨の彫った細い溝と、溶けた小さな穴
	vec3 c=dec(vivid?COLOR.rgb*(fresh>0.5?base:vec3(1.0)):base)*mix(0.55,1.4,f)*mix(1.0,0.8+0.4*ff,near)*mix(1.0,0.75+0.5*fine,close)*(1.0-0.55*rill)*(1.0-0.5*pit*close*(1.0-leaf));
	c*=mix(1.0,mix(0.5,1.25,smoothstep(0.15,0.85,run)),wall*(1.0-fresh)); // 雨だれの黒い筋。割れ口にはまだ無い
	if(leaf>0.0){ float leafy=close>0.0?smoothstep(0.35,0.65,vnoise(p*19.0+5.0)):0.5; float l=vnoise(p*1.3)*0.6+(near>0.0?vnoise(p*3.7):0.5)*0.4; c*=mix(vec3(1.0),(0.30+1.9*l*l)*mix(1.0,0.35+1.3*smoothstep(0.30,0.72,fine),close)*mix(1.0,0.45+1.1*smoothstep(0.25,0.75,ff),near)*mix(1.0,0.5+0.9*leafy,close)*mix(vec3(1.0),vec3(1.35,1.10,0.75),smoothstep(0.45,0.8,vnoise(p*0.33+9.0))),leaf); h+=(l*0.9+ff*0.14*near+fine*0.05*close+leafy*0.05*close)*leaf; } // こんもりした木々
	NORMAL=bump(NORMAL,VERTEX,h); ROUGHNESS=0.95; SPECULAR=0.35*(1.0-leaf)*(1.0-k); AO=1.0-k;
	vec3 o=vec3(0.0); if(k>0.0){ c*=1.0-0.35*smoothstep(3.0,1.0,p.y); o=c*dusk(p,normalize(NORMAL*mat3(VIEW_MATRIX*MODEL_MATRIX)),deep)*k+ribs(p,n,deep,dist); c*=1.0-k; }
#ifdef REBIRTH
	c=mix(c,re_dust*(0.6+0.7*vnoise(re_p*6.0)),re.x)*(1.0-re.z); o=o*(1.0-re.x)*(1.0-re.z)+re_light*re.y;
#endif
	ALBEDO=enc(c); EMISSION=enc(o); FOG=vec4(haze_col,(1.0-exp(-dist*haze_density))*(1.0-smoothstep(8.0,24.0,deep))); // 洞窟の奥へは、外の霞は届かない
}
