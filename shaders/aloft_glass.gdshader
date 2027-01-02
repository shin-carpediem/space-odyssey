shader_type spatial;
render_mode unshaded,fog_disabled,shadows_disabled,depth_draw_opaque;
#include "aloft_sky.gdshaderinc"
// 透ける物。kind 0: 街の床。鏡に見えるが、じつは透けていて、映って見えるのは、さかさに置いた下の街 / 1: 昇る穴の上の口をふさぐ光。近づくと消える / 2: 怪物の鏡から床へ落ちる、朱の光の幕 (life/lacquer.gd)
uniform int kind=0; varying vec3 w; varying vec2 uv; varying float size;
uniform vec3 foot; uniform vec3 way; uniform vec4 beam; // 光の幕: 床の帯の通る所、伸びる向き、[近い端, 遠い端, 鏡の下の縁, 濃さ]。UV: [近い〜遠い, 床〜鏡]
void vertex(){ if(kind==2) VERTEX=mix(foot+way*mix(beam.x,beam.y,UV.x),vec3(0.0,beam.z+mix(3.0,26.0,UV.x),0.0),UV.y); w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; uv=UV; size=COLOR.r*40.0; }
void fragment(){
	float dist=length(VERTEX); vec3 v=turn*normalize(w-CAMERA_POSITION_WORLD); 
	if(kind==1){ ALBEDO=vec3(0.80,0.88,0.97); ALPHA=smoothstep(14.0,46.0,dist); }
	else if(kind==2){ float a=1.0-uv.y; ALBEDO=mix(vec3(0.95,0.16,0.04),vec3(1.25,0.50,0.25),a*a); ALPHA=beam.w*(0.05+0.36*a*a)*(0.7+0.6*texture(tile,vec2(uv.x*0.7,uv.y*0.05)).b); }
	else { float px=max(length(fwidth(uv))*0.6,0.0008), R=length(uv), ang=atan(uv.y,uv.x), ring=abs(fract(R/6.0)-0.5)*6.0, k=floor(R/6.0)*6.0+6.0, sp=abs(fract(ang/6.2831853*k+floor(R/6.0)*0.5)-0.5)*6.2831853*R/k, seam=max(line(3.0-ring,0.022,px),line(sp,0.022,px));
		float f=pow(1.0-abs(v.y),3.0), a=mix(0.40,0.20,f)+0.10*texture(tile,uv*0.02).b; vec3 c=mix(vec3(0.72,0.79,0.87),heaven(reflect(v,vec3(0.0,1.0,0.0)),1.0),0.55)*vec3(0.93,0.96,1.0); c=mix(c,vec3(0.30,0.39,0.51),seam); a=max(a,seam*0.55);
		float rim=line(abs(R-size+0.9),0.14,px); c=mix(c,vec3(0.50,0.92,1.10),rim); a=max(a,rim); ALBEDO=haze(c,v,dist); ALPHA=clamp(a,0.0,1.0); }
}
