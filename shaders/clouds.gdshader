shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
#include "screen.gdshaderinc"
global uniform float game_time;
#include "noise.gdshaderinc"
uniform vec3 sun; uniform vec3 tint=vec3(1.0); uniform float cover=0.5; uniform float seed;
varying vec3 dir;
void vertex(){ dir=normalize(VERTEX); }
void fragment(){
	vec3 p=dir*5.0+seed+game_time*0.003;
	float n=fbm(p+fbm(p*2.0)*0.9);
	float a=smoothstep(1.0-cover,1.25-cover,n+0.04);
	float day=smoothstep(-0.15,0.35,dot(normalize(dir),sun));
	ALBEDO=tint*(0.02+day*0.75)*mix(1.0,0.75,a);
	ALPHA=a*0.85*smoothstep(30.0,350.0,length(VERTEX));
	ALBEDO=enc(ALBEDO);
}
