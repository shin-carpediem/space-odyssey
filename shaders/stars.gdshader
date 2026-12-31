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
	POSITION.xy+=(UV*2.0-1.0)*(3.0+COLOR.a*7.0)*max(VIEWPORT_SIZE.y/720.0,1.0)/VIEWPORT_SIZE*2.0*POSITION.w; // 点の大きさの指定は、ブラウザによって効かないので、向きを変えない板を置く
}
void fragment(){
	float r=length(UV-0.5)*2.0;
	ALBEDO=COLOR.rgb*(0.5+COLOR.a)*fade*seen; ALPHA=min(smoothstep(0.40,0.15,r)+0.35*pow(max(1.0-r,0.0),2.0),1.0);
	ALBEDO=enc(ALBEDO);
}
