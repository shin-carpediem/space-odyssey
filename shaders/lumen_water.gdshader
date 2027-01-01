shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_disabled,fog_disabled,shadows_disabled;
#include "noise.gdshaderinc"
#include "lumen.gdshaderinc"
// 黒い浅い水の面。足もとからひろがる輪、渡っていく波の先、街の灯りを拾うさざ波のきらめき。warn: 攻めが当たる所 (life/section.gd) [まん中, 半幅 x, 半幅 z, 向き, 満ちた割合]
uniform vec4 warn_at=vec4(0.0); uniform vec4 warn=vec4(0.0);
varying vec3 w; varying flat vec3 eye; void vertex(){ w=(home*MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; eye=(home*vec4(CAMERA_POSITION_WORLD,1.0)).xyz; }
void fragment(){
	vec3 v=w-eye; float dist=length(v); v/=dist; float px=max(length(dFdx(w)),length(dFdy(w))), d=distance(w.xz,heart.xz), x=front-d, r=mod(x,gap); vec3 o=vec3(0.0);
	if(x>0.0) o+=PINK*(ln(r,0.07,px)*0.8+0.12*exp(-r*0.10)+0.30*ln(r-3.0,0.05,px)+0.15*ln(r-8.0,0.04,px))*exp(-dist*0.004);
	float f=distance(w.xz,feet.xz); if(feet.w>0.0&&f<feet.w*1.2){ float run=fract(TIME*0.22); for(int i=0;i<3;i++){ float q=fract(run+float(i)/3.0); o+=mix(PINK,CYAN,q)*ln(f-q*feet.w,0.018,px)*(1.0-q)*1.0; } o+=PINK*0.11*smoothstep(feet.w,0.0,f)*(0.6+0.8*vnoise(vec3(w.xz*1.3,TIME*0.3))); } // 歩く人の足もとから、ゆっくりひろがる
	float rip=vnoise(vec3(w.xz*vec2(0.9,0.9),TIME*0.25))*0.6+vnoise(vec3(w.xz*2.7,TIME*0.4))*0.4; vec3 to=normalize(heart-w); float path=pow(max(dot(normalize(v.xz),normalize(to.xz)),0.0),10.0); // 街の灯りの、水の上の道
	o+=mix(PINK,CYAN,smoothstep(0.55,0.75,vnoise(vec3(w.xz*0.05,3.0))))*pow(rip,5.0)*path*1.6*smoothstep(0.0,0.3,1.0-abs(v.y))*wave(heart+vec3(20.0,0.0,0.0)).x*exp(-dist*0.006);
	if(warn.w>0.0){ vec2 q=w.xz-warn_at.xz; float s=sin(warn.z), c=cos(warn.z); q=abs(vec2(q.x*c-q.y*s,q.x*s+q.y*c)); vec2 e=warn.xy-q; float in_=min(e.x,e.y);
		if(in_>-1.0) o=o*(in_>0.0?0.25:1.0)+WARN*(ln(in_,0.06,px)*(0.6+0.8*warn.w)+step(0.0,in_)*(0.05+0.16*warn.w)+step(0.0,in_)*ln(in_-(1.0-warn.w)*min(warn.x,warn.y),0.05,px)*0.9); } // 縁から内へ寄る線が、まん中に着いた時に落ちる
	o+=damp(v,dist)*0.5; ALBEDO=o; }
