shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_disabled,fog_disabled;
#include "screen.gdshaderinc"
#include "air.gdshaderinc"
global uniform float atmo_amount; varying float seen;
uniform float fade=1.0;
void vertex(){
	seen=earthly>0.5?mix(1.0,starlit(earth_air(normalize(VERTEX))),atmo_amount):1.0;
	POSITION=PROJECTION_MATRIX*vec4(mat3(VIEW_MATRIX)*VERTEX,1.0);
	POSITION.z=POSITION.w*1e-7;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	POSITION.z=POSITION.w*-0.999999; // OpenGL の奥は -1
#endif
	POINT_SIZE=2.0+COLOR.a*7.0;
}
void fragment(){
	float r=length(POINT_COORD-0.5)*2.0;
	ALBEDO=COLOR.rgb*(0.4+COLOR.a*2.0)*fade*seen; ALPHA=pow(max(1.0-r,0.0),1.5);
	ALBEDO=enc(ALBEDO);
}
