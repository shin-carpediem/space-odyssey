shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,fog_disabled;
#include "screen.gdshaderinc"
uniform vec3 col; uniform vec3 sun; uniform float fade=1.0; global uniform float atmo_amount;
varying vec3 wn;
void vertex(){ wn=NORMAL; }
void fragment(){
	float f=max(dot(normalize(NORMAL),VIEW),0.0); const float f0=0.38; // f0: 星の縁が見える向き
	float g=f<f0?pow(f/f0,2.2):mix(0.04,1.0,exp(-(f-f0)*7.0));
	float e=dot(normalize(wn),sun); float day=smoothstep(-0.3,0.35,e);
	// 足さずに重ねる: 厚い空気は後ろを隠すので、明るい地面の上でも白く飛ばない。縁は地面のきわで白み、外へ向かって深い色に抜ける
	vec3 c=mix(col*col*0.55,mix(col,vec3(1.0),0.12)*0.8,smoothstep(0.1,1.0,g));
	c=mix(c,vec3(1.0,0.42,0.16)*0.75,smoothstep(0.3,-0.12,e)*0.75*smoothstep(0.0,0.5,g)); // 昼と夜の境は夕焼けの帯
	ALBEDO=enc(c*day); ALPHA=clamp(g*0.86*smoothstep(-0.3,0.1,e)*fade*(1.0-0.9*atmo_amount),0.0,1.0); // 大気の底から見上げる別の星は、縁の光が空に埋もれる
}
