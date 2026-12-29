shader_type spatial;
render_mode unshaded,blend_premul_alpha,depth_draw_never,cull_disabled,fog_disabled,shadows_disabled;
#include "noise.gdshaderinc"
#include "screen.gdshaderinc"
#include "crag.gdshaderinc"
// 空中に寝かせて開く陣。昼の空でも線が読めるよう、内側はすすけた煙で後ろの空を暗くする
uniform vec3 col; uniform float open=0.0; uniform float gone=0.0; uniform float hot=0.0;
void fragment(){
	vec4 s=crag(UV*2.0-1.0,open,gone,hot,TIME);
	vec3 c=mix(col,vec3(1.0,0.8,0.5),0.4)*s.x*1.5+col*s.y*0.6+vec3(1.0,0.10,0.01)*s.z*0.9+vec3(1.0,0.42,0.10)*s.z*s.z*0.28;
	ALBEDO=enc(c); ALPHA=max(veil(c),s.w*mix(0.55,0.95,hot*smoothstep(CORE+0.03,CORE-0.03,length(UV*2.0-1.0))));
}
