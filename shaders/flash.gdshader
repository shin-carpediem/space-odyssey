shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,fog_disabled,shadows_disabled;
#include "haven.gdshaderinc"
// 広がる光の輪
uniform vec4 col:source_color=vec4(1.0); uniform float fade=1.0;
void fragment(){
	if(sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard; // 守りの円の中には描かない
	ALBEDO=col.rgb; ALPHA=fade;
}
