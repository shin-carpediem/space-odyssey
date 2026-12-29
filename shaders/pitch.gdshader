shader_type spatial;
render_mode unshaded,fog_disabled,shadows_disabled;
#include "haven.gdshaderinc"
// 光を返さない、まっ黒な玉
void fragment(){
	if(sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard; // 守りの円の中には描かない
	ALBEDO=vec3(0.0);
}
