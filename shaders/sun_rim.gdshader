shader_type spatial;
render_mode unshaded,cull_disabled,blend_premul_alpha,depth_draw_never,fog_disabled,shadows_disabled;
#include "noise.gdshaderinc"
#include "screen.gdshaderinc"
// 黒い太陽の後ろの一枚。昼の空を丸く暗くし、ふちに細く白い光を出す。光は一周そろわず、所々で切れ、長く流れる。いつもこちらを向く
global uniform float game_time; uniform float fade=1.0;
varying vec2 q;
void vertex(){ q=UV*2.0-1.0; vec3 o=MODEL_MATRIX[3].xyz; float s=length(MODEL_MATRIX[0].xyz); vec3 up=normalize(MODEL_MATRIX[1].xyz), z=normalize(CAMERA_POSITION_WORLD-o), x=normalize(cross(up,z)), y=cross(z,x);
	float d=distance(CAMERA_POSITION_WORLD,o), seen=d/sqrt(max(d*d-s*s,1.0)); q*=5.0; POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(o+(x*q.x+y*q.y)*s*seen,1.0); POSITION.z=-POSITION.w*0.99999; } // 奥行きは、いちばん奥 (Web 版では -1 の側)。腕も、山も、手前に残る // seen: 近くでは、玉のふちが手前にせり出して見える分
void fragment(){
	float r=length(q); vec2 a=q/max(r,1e-3); float t=game_time*0.05;
	float long_=fbm(vec3(a*1.7,t)), thin=vnoise(vec3(a*9.0,t*2.0+r*0.35)), gap=smoothstep(0.30,0.55,vnoise(vec3(a*1.3+4.0,t*0.7)));
	float ring=exp(-abs(r-1.0)/0.030)*mix(0.22,1.0,gap)+exp(-max(r-1.0,0.0)/0.10)*0.62*mix(0.18,1.0,gap), flow=exp(-max(r-1.0,0.0)*mix(5.5,1.5,smoothstep(0.35,0.7,long_)))*(0.30+0.9*thin)*mix(0.35,1.0,long_);
	vec3 light=vec3(0.96,0.97,1.0)*(ring*1.9+flow*0.62)*step(0.9,r); float dark=0.88*smoothstep(4.3,1.15,r)*smoothstep(4.6,1.8,r+0.5*(long_-0.5));
	ALBEDO=(enc_add(light)+vec3(0.012,0.013,0.020)*dark)*fade; ALPHA=clamp(max(dark,ring),0.0,1.0)*fade;
}
