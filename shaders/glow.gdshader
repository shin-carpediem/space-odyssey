shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_disabled,fog_disabled;
#include "screen.gdshaderinc"
uniform vec3 col; uniform float inner=0.2; uniform float sky=0.0; global uniform float atmo_amount;
void vertex(){
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0]*length(MODEL_MATRIX[0]),INV_VIEW_MATRIX[1]*length(MODEL_MATRIX[1]),INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	float r=length(UV-0.5)*2.0;
	ALBEDO=col*(pow(max(1.0-r,0.0),3.0)*1.6+exp(-max(r-inner,0.0)*16.0)*0.8*step(r,1.0)*(1.0-r));
	ALBEDO*=1.0-0.7*sky*atmo_amount; // 大気の中から見る恒星は、にじみが空に埋もれる
	ALBEDO=enc_add(ALBEDO);
}
