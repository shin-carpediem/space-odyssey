shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled,fog_disabled,shadows_disabled;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "crypt.gdshaderinc"
// 床を走る氷の割れ目 (life/intro_ice.gd)。割れた後から、白い霜が両側へ羽のように広がる。UV=(道のり0〜1, 幅-1〜1) UV2=(伸びはじめる時, 長さm)
uniform vec3 col; uniform float grow=0.0; uniform float fade=1.0; // col: 割れ目の底の色
varying vec3 q; varying vec3 eye;
void vertex(){ q=(crypt_to*MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; eye=(crypt_to*vec4(CAMERA_POSITION_WORLD,1.0)).xyz; }
void fragment(){
	float x=UV.x*UV2.y, s=UV2.x*37.0, at=UV2.x+UV.x*(1.0-UV2.x), age=clamp((grow*1.08-at)/0.34,0.0,1.0), ends=smoothstep(0.0,0.05,UV.x)*smoothstep(1.0,0.86,UV.x);
	float k=x*0.42+s, a=floor(k), jag=(mix(hash13(vec3(a,s,1.0)),hash13(vec3(a+1.0,s,1.0)),fract(k))-0.5)*0.42; // まっすぐな割れが、角で折れる
	float d=abs(UV.y-jag), fern=vnoise(vec3(q.xz*2.2,s))*0.6+vnoise(vec3(q.xz*7.0,s+4.0))*0.4;
	float wide=age*(0.25+0.55*vnoise(vec3(x*0.45,s,2.0)))*ends, white=smoothstep(-0.02,0.30,wide-d+(fern-0.5)*0.55*age)*step(0.001,age)*smoothstep(1.0,0.75,abs(UV.y));
	float w=0.022*ends*(0.15+1.3*vnoise(vec3(x*1.3,s,6.0))), px=fwidth(UV.y); w=max(w,px*0.8*ends); float gap=smoothstep(w,w*0.5,d)*smoothstep(0.0,0.06,age), lip=smoothstep(w*4.0,w,d)*smoothstep(0.0,0.06,age)*(1.0-gap);
	vec3 l=crypt_light(q,vec3(0.0,1.0,0.0))*8.0+0.035; vec3 c=vec3(0.74,0.87,0.94)*l*(0.35+1.1*fern+lip*0.8); c=mix(c,col*0.015,gap);
	ALBEDO=enc(c*used_to(eye)); ALPHA=max(white*(0.25+0.75*fern),max(gap,lip*0.7))*fade; }
