shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
#include "noise.gdshaderinc"
#include "fog.gdshaderinc"
uniform vec3 col; uniform float seed; uniform vec3 sun; uniform float body=0.4;
varying vec3 p; varying vec3 ls;
void vertex(){ p=VERTEX; ls=sun*mat3(MODEL_MATRIX); }
void fragment(){
	float r=length(p.xz)*2.0; // メッシュは直径1の板
	float s=vnoise(vec3(r*28.0,seed,0.0))*0.6+vnoise(vec3(r*110.0,seed,4.0))*0.4;
	float a=smoothstep(0.55,0.6,r)*smoothstep(1.0,0.95,r)*smoothstep(0.2,0.65,s);
	// 本体が落とす影
	vec3 q=p*2.0; float along=dot(q,ls); float off=length(q-ls*along);
	float shade=along<0.0?smoothstep(body-0.015,body+0.015,off):1.0;
	ALBEDO=col*(0.03+shade)*(0.6+s*0.6); ALPHA=a*0.85;
	FOG=haze_to(length(VERTEX),normalize((INV_VIEW_MATRIX*vec4(-VIEW,0.0)).xyz));
	ALBEDO=enc(ALBEDO);
}
