shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_disabled,fog_disabled;
#include "screen.gdshaderinc"
uniform vec3 col; uniform float fade=1.0; uniform float inner=0.2; uniform float sky=0.0; uniform float rays=0.0; global uniform float atmo_amount;
void vertex(){
	float z=1.0-0.5*sky*atmo_amount;
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0]*length(MODEL_MATRIX[0])*z,INV_VIEW_MATRIX[1]*length(MODEL_MATRIX[1])*z,INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	float r=length(UV-0.5)*2.0;
	ALBEDO=col*(pow(max(1.0-r,0.0),3.0)*1.6+exp(-max(r-inner,0.0)*16.0)*0.8*step(r,1.0)*(1.0-r));
	if(rays>0.0){ // 爆発の光条。細い筋が四方へ走り、横一文字の閃きが重なる
		vec2 d=UV-0.5; float a=atan(d.y,d.x);
		float sp=pow(abs(sin(a*3.0+0.7)*sin(a*7.0+2.1)),6.0)+pow(abs(sin(a*11.0+4.0)),40.0)*0.5;
		ALBEDO+=col*rays*(sp*pow(max(1.0-r,0.0),1.6)*2.5+exp(-abs(d.y)*90.0)*pow(max(1.0-abs(d.x)*2.0,0.0),2.0)*1.5);
	}
	ALBEDO*=fade*fade; ALBEDO*=1.0-0.8*sky*atmo_amount; // 大気の中から見る恒星は、にじみが空に埋もれる
	ALBEDO=enc_add(ALBEDO);
}
