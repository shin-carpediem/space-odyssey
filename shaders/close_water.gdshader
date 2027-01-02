shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_always,cull_back,fog_disabled,shadows_disabled;
#include "noise.gdshaderinc"
// 宙を走る水 (magic/close.gd)。張った一本の流れか、手もとの玉。後ろの景色が曲がって透け、縁は、後ろが暗ければ明るく、明るければ暗く出るので、背景に溶けない。色は画面の色のまま扱う
// gloom: 明かりの当たらない黒い所では1。透ける景色がないので、縁を太く明るくして形を見せる
// 形は筒一つ。頂点は (cos, 先への割合 0〜1, sin)。way: 流れの道すじ (三次の曲線)
uniform vec3 way[4]; uniform float head=1.0; uniform float tail=0.0; uniform float wide=0.19; uniform float ball=0.0; uniform float now=0.0; uniform float long=10.0; uniform float gloom=0.0;
uniform sampler2D view:hint_screen_texture,filter_linear,repeat_disable;
varying vec3 nv; varying vec2 uv; varying float thin; varying vec3 axis;
vec3 on(float t){ float s=1.0-t; return way[0]*s*s*s+way[1]*3.0*s*s*t+way[2]*3.0*s*t*t+way[3]*t*t*t; }
void vertex(){
	float u=VERTEX.y; vec3 c,n; float r;
	if(ball>0.0){ float y=u*2.0-1.0; r=sqrt(max(1.0-y*y,0.0)); n=vec3(VERTEX.x*r,y,VERTEX.z*r); float wob=1.0+0.035*sin(now*17.0+n.y*5.0)+0.025*sin(now*23.0+n.x*6.0); VERTEX=way[0]+n*ball*wob; thin=1.0; }
	else{
		float t=mix(tail,head,u); c=on(t); vec3 y=normalize(on(t+0.004)-on(t-0.004)), x=normalize(cross(y,vec3(0.05,1.0,0.02))), z=cross(x,y); float d=t*long;
		r=wide*(1.0+0.10*sin(d*2.3-now*31.0)+0.07*sin(d*5.1-now*43.0))*pow(clamp((1.0-u)*(head-tail)*long/0.55,0.0,1.0),0.5)*pow(clamp(u*(head-tail)*long/2.2,0.0,1.0),0.6); // 先は丸く、尾は細る
		n=x*VERTEX.x+z*VERTEX.z; VERTEX=c+n*r; thin=clamp(r/wide,0.0,1.0); }
	axis=ball>0.0?vec3(0.0):normalize(mat3(MODELVIEW_MATRIX)*(on(mix(tail,head,u)+0.004)-on(mix(tail,head,u)-0.004)));
	nv=mat3(MODELVIEW_MATRIX)*n; uv=vec2(atan(VERTEX.x,VERTEX.z),u); uv=vec2(0.0,mix(tail,head,u)*long); NORMAL=n;
}
void fragment(){
	vec3 n=normalize(nv); vec3 v=normalize(VERTEX); vec3 side=normalize(v-axis*dot(v,axis)+vec3(0.0,0.0,-0.0001)); float face=clamp(-dot(n,side),0.0,1.0), edge=pow(1.0-face,mix(2.6,1.7,gloom)); // 流れを縦に見る時も、真ん中は透けるよう、筒の切り口の向きで測る
	vec2 bend=n.xy*vec2(-1.0,1.0)*0.055*(0.4+edge*1.6)/max(0.35,-VERTEX.z*0.16); vec3 bg=texture(view,clamp(SCREEN_UV+bend,0.002,0.998)).rgb, flat_=textureLod(view,SCREEN_UV,0.0).rgb; float lum=dot(flat_,vec3(0.3,0.55,0.15)); float dark=smoothstep(0.52,0.30,lum);
	vec3 rim=mix(vec3(0.06,0.14,0.18),vec3(0.78,0.93,0.97)*(1.0+0.25*gloom),dark); vec3 c=mix(bg*vec3(0.86,0.98,1.0)+vec3(0.02,0.05,0.06)*dark,rim,clamp(edge*1.0,0.0,0.88));
	float run=uv.y*1.1-now*26.0; float band=ball>0.0?smoothstep(0.82,0.95,n.y*0.8+n.x*-0.4+0.12*sin(now*9.0)):smoothstep(0.62,0.76,vnoise(vec3(n.x*5.0+1.0,n.y*5.0,run*0.35)))*0.40; // 流れに乗って走る光の筋
	c+=vec3(0.75,0.88,0.92)*band*(0.30+0.5*dark)+vec3(1.0)*pow(clamp(dot(n,normalize(vec3(-0.35,0.8,0.45))),0.0,1.0),24.0)*0.8;
	ALBEDO=c; ALPHA=smoothstep(0.0,0.08,thin);
}
