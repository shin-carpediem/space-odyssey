shader_type spatial;
render_mode unshaded,blend_premul_alpha,depth_draw_never,cull_disabled,fog_disabled,shadows_disabled;
#include "screen.gdshaderinc"
#include "sigil.gdshaderinc"
uniform vec3 col; uniform float seed=1.0; uniform float open=1.0; uniform float fade=1.0; uniform float heat=0.0; uniform int sides=6;
void fragment(){
	vec2 s=sigil(UV*2.0-1.0,sides,seed,open,TIME);
	vec3 c=(mix(col,vec3(1.0),0.12+0.35*heat)*s.x*(1.5+heat*1.8)+col*s.y*(0.4+heat*0.7))*fade;
	ALBEDO=enc(c); ALPHA=veil(c);
}
