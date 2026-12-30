shader_type spatial;
render_mode unshaded,blend_premul_alpha,depth_draw_never,cull_back,fog_disabled,shadows_disabled;
#include "haven.gdshaderinc"
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
// 筒を光の流れに見せる。y=0 が根元、y=1 が先端
uniform vec3 col; uniform float len=20.0; uniform float fade=1.0; uniform float head=1.0; uniform float core=0.0; uniform float flare=0.0; uniform float fray=0.0; uniform float solid=0.0; // fray: 先端の、細くなりながらほどけて消える長さ (len と同じ物差し) / solid: 向こうが透けない、輪郭のはっきりした濃い光線
varying float y;
void vertex(){
	y=VERTEX.y; float a=UV.x*6.2831853;
	VERTEX.xz*=(1.0+0.09*sin(y*len*0.5-TIME*34.0+a*2.0)+0.05*sin(y*len*1.3-TIME*51.0+a*3.0))*mix(smoothstep(0.0,0.05,y)*0.75+0.25,1.0+flare*y*y,step(0.001,flare))*mix(1.0,0.03+0.97*pow(y,0.6),step(0.001,solid))*(fray>0.0?mix(0.3,1.0,smoothstep(0.0,fray,(1.0-y)*len)):1.0); // solid は手もとの一点から先へ広がる
}
void fragment(){
	if(sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard; // 守りの円の中には描かない
	if(y>head) discard;
	float a=UV.x*6.2831853+y*len*0.12-TIME*3.0,f=clamp(dot(NORMAL,VIEW),0.0,1.0);
	float n=fbm(vec3(cos(a)*1.6,sin(a)*1.6,y*len*0.13-TIME*7.0)),m=fbm(vec3(cos(a)*3.5,sin(a)*3.5,y*len*0.05-TIME*4.0+9.0));
	float body=pow(f,1.4)*(0.25+2.6*n*n)+pow(f,3.0)*smoothstep(0.5,0.75,m)*1.6;
	float hot=pow(f,0.8)*(0.75+0.5*n);
	float ends=mix(1.0,1.0-smoothstep(0.35,1.0,y+n*0.4-0.2),step(0.001,flare)); if(fray>0.0) ends*=smoothstep(0.0,0.7,(1.0-y)*len/fray-n*0.6); // 流れの濃い所ほど先まで残る
	vec3 flow=col*body*1.5; flow*=1.0/(1.0+0.45*max(flow.r,max(flow.g,flow.b))); // 色を保ったまま明るさを丸める。白く飛ばさない
	vec3 c=(mix(flow,mix(col*1.5,vec3(1.0),pow(f,2.5)*0.85)*hot*1.5,core)+col*exp(-(head-y)*len*0.4)*f*step(head,0.999))*fade*ends;
	float al=veil(c);
	if(solid>0.0){ // 外は濃い色の鞘で、縁ほど暗く締まる。芯は白く、流れの筋が走る
		vec3 sheath=mix(col*0.12,col*(0.55+0.5*n),smoothstep(0.0,0.55,f)); vec3 heart=mix(col*1.3,vec3(1.0),smoothstep(0.15,0.75,f))*(0.85+0.15*n);
		c=mix(sheath,heart,core)*fade; al=mix(mix(0.94,0.3,smoothstep(0.45,0.9,f)),0.94,core)*min(fade*4.0,1.0); // 鞘のまん中は薄く、芯の白が見える
	}
	ALBEDO=enc(c)*mix(1.0,al,step(0.001,solid)); ALPHA=al;
}
