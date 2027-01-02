shader_type spatial;
render_mode cull_disabled,unshaded; // 大地の陰にあるので、日は直接受けない。空の明るさだけで見える
#include "fog.gdshaderinc"
#include "peel.gdshaderinc"
// 裂け目の奥の、継ぎ目のない暗い体。目も口も光もない。大きな裂け目では内側から押して丸くせり出し、うねりに合わせて、張るとなめらかに光り、緩むと横のしわが寄る
global uniform vec3 sky_col;
varying vec2 uv; varying float taut;
float swelling(float s,float a,float t,float r,float pull){
	float e=sag(s), b=exp(-pow((s-tears[0].x)/(tears[0].z*0.95),2.0))*(1.0-e)*smoothstep(-1.45,-0.7,a)*smoothstep(1.25,0.5,a), off=mix(min(11.0,3.0+r*0.3),clamp(r*0.2,0.5,7.0)*0.85,smoothstep(0.72,0.9,t));
	float fold=sin(t*48.0+2.2*nz(vec2(s*2.0-tm*6.0,t*60.0))+0.03*s)*(1.0-pull); // 緩んだ皮の、横へ渡るしわ
	return mix(off,-3.5-4.5*pull-1.6*nz(vec2(s*1.6-tm*9.0,t*55.0))+0.9*fold,b)+e*r*0.7;
}
void vertex(){
	float s=VERTEX.x*2.0*size.x,t=0.5-VERTEX.z,r=rad(s),a=-HALF_PI+t*2.75*smoothstep(5.0,14.0,r),z=lead(s),s1=s+1.5,r1=rad(s1),t1=t+0.01; taut=0.5+0.5*roll(tears[0].x); uv=vec2(s,t*90.0);
	vec3 p=put(s,prof(s,r,z,a,swelling(s,a,t,r,taut))), x=put(s1,prof(s1,r1,lead(s1),a,swelling(s1,a,t,r1,taut))), y=put(s,prof(s,r,z,a+0.0275,swelling(s,a+0.0275,t1,r,taut))); VERTEX=p; NORMAL=normalize(cross(x-p,y-p));
}
void fragment(){
	vec3 up=(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz; float sky=clamp(dot(normalize(up),sky_up)*0.5+0.5,0.0,1.0), fr=pow(1.0-abs(dot(NORMAL,VIEW)),3.0), s=vnoise(vec3((uv.x-tm*7.0)*0.055,uv.y*0.10,2.0))*0.7+vnoise(vec3((uv.x-tm*7.0)*0.13,uv.y*0.45,7.0))*0.3;
	float foot=smoothstep(8.0,42.0,uv.y); // 足もとは暗く沈める。明るいと、裂け目の下に尖った形が立って見える
	ALBEDO=enc(sky_col*(0.004+foot*(0.006+0.085*pow(sky,3.0)*(0.7+0.6*smoothstep(0.4,0.7,s))+0.05*fr*sky))); FOG=haze(length(VERTEX)); // 上を向いた所ほど空を映し、下へ回り込む所は黒く沈む。丸みは、この差で読める
}
