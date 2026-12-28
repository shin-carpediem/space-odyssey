shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,fog_disabled;
#include "screen.gdshaderinc"
uniform vec3 col; uniform vec3 sun; uniform float fade=1.0; global uniform float atmo_amount;
varying vec3 wn;
void vertex(){ wn=NORMAL; }
void fragment(){
	float f=max(dot(normalize(NORMAL),VIEW),0.0); const float f0=0.38;
	float g=f<f0?pow(f/f0,2.5):mix(0.05,1.0,exp(-(f-f0)*9.0));
	ALBEDO=col*g*smoothstep(-0.35,0.4,dot(normalize(wn),sun))*fade*0.9*(1.0-0.9*atmo_amount); // 大気の底から見上げる別の星は、縁の光が空に埋もれる
	ALBEDO=enc_add(ALBEDO);
}
