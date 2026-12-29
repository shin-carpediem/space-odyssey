shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
#include "noise.gdshaderinc"
#include "fog.gdshaderinc"
uniform vec3 col; uniform float seed; uniform vec3 sun; uniform float body=0.4;
varying vec3 p; varying vec3 ls;
void vertex(){ p=VERTEX; ls=normalize(sun*mat3(MODEL_MATRIX)); }
void fragment(){
	float r=length(p.xz)*2.0; // メッシュは直径1の板
	float w=fwidth(r); vec2 fine=clamp(1.5-w*vec2(28.0,110.0)*1.5,0.0,1.0); // 画素より細かい筋は、ならす。遠くで点線に見えない
	float s=mix(0.5,vnoise(vec3(r*28.0,seed,0.0)),fine.x)*0.6+mix(0.5,vnoise(vec3(r*110.0,seed,4.0)),fine.y)*0.4;
	float a=smoothstep(0.55-w*0.5,0.6+w*0.5,r)*smoothstep(1.0,0.95-w,r)*smoothstep(0.2,0.65,s);
	// 本体が落とす影
	vec3 q=p*2.0; float along=dot(q,ls); float off=length(q-ls*along);
	float shade=along<0.0?smoothstep(body-0.015-w*0.5,body+0.015+w*0.5,off):1.0;
	ALBEDO=col*(0.03+shade)*(0.6+s*0.6); ALPHA=a*0.85;
	FOG=haze_to(length(VERTEX),normalize((INV_VIEW_MATRIX*vec4(-VIEW,0.0)).xyz));
	ALBEDO=enc(ALBEDO);
}
