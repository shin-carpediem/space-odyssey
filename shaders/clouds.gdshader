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
	float e=dot(normalize(dir),sun); float day=smoothstep(-0.15,0.35,e);
	float lit=clamp(0.5+(n-fbm(p+sun*0.12))*3.5,0.0,1.0); // 太陽の側が明るく、反対側と厚い底は陰る
	vec3 warm=mix(vec3(1.0,0.5,0.28),vec3(1.0),smoothstep(0.0,0.4,e)); // 朝夕は茜色
	ALBEDO=tint*warm*(0.02+day*0.9)*mix(0.42,1.0,lit)*mix(1.0,0.8,smoothstep(0.3,1.0,a));
	ALPHA=a*0.85*smoothstep(30.0,350.0,length(VERTEX));
	ALBEDO=enc(ALBEDO);
}
