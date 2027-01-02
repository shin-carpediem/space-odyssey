shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled,fog_disabled,shadows_disabled;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "crypt.gdshaderinc"
// 石室の床をはう白い冷気と、目の前の息 (breath)。life/intro_ice.gd。UV: 板の中の -1〜1
uniform float amount=0.0; uniform bool breath=false; uniform float age=0.0; global uniform float game_time;
varying vec3 q; varying vec3 eye;
void vertex(){ q=(crypt_to*MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; eye=(crypt_to*vec4(CAMERA_POSITION_WORLD,1.0)).xyz; }
void fragment(){
	float a; float r=length(UV);
	if(breath){ float n=vnoise(vec3(UV*1.8,age*1.5))*0.65+vnoise(vec3(UV*4.5,age*2.0+5.0))*0.35; a=smoothstep(1.0,0.15,r+(n-0.5)*0.9)*n; }
	else { vec2 way=normalize(q.xz+0.001); vec3 p=vec3(q.xz-way*game_time*0.35,q.y*3.0+game_time*0.12); float n=vnoise(p*vec3(0.32,0.32,1.0))*0.65+vnoise(p*vec3(0.95,0.95,1.0)+7.0)*0.35;
		a=smoothstep(0.38,0.85,n)*smoothstep(1.0,0.55,r)*smoothstep(1.0,5.0,length(VERTEX))*smoothstep(0.02,0.10,abs(eye.y-q.y)/max(distance(eye,q),0.01)); } // まん中から外へ、ゆっくり流れる
	ALBEDO=enc((COLD*0.16*crypt_lines+crypt_col*crypt_core.w*0.05/(1.0+dot(q.xz,q.xz)*0.02)+(breath?0.11:0.012))*used_to(eye)); ALPHA=a*amount; }
