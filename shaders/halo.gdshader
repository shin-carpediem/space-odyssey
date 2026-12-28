shader_type spatial;
render_mode unshaded,blend_premul_alpha,depth_draw_never,depth_test_disabled,cull_disabled,fog_disabled,shadows_disabled;
#include "screen.gdshaderinc"
#include "sigil.gdshaderinc"
// 再生の陣。circle と同じ図形を、線だけで、地面や物に隠されずに描く。起伏があっても円が欠けない
uniform vec3 col; uniform float seed=1.0; uniform float open=1.0; uniform float fade=1.0; uniform float heat=0.0; /* circle と同じ名前で受けるだけ */ uniform int sides=6;
void fragment(){
	vec3 c=mix(col,vec3(1.0),0.12)*sigil(UV*2.0-1.0,sides,seed,open,TIME).x*0.9*fade; // 白く飛ばさない。足もとを通る線が光の帯になる
	ALBEDO=enc(c); ALPHA=veil(c);
}
