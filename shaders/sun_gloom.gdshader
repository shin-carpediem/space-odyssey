shader_type spatial;
render_mode unshaded,cull_front,blend_mix,depth_draw_never,depth_test_disabled,fog_disabled,shadows_disabled;
#include "noise.gdshaderinc"
// くぼ地の中の地面だけを暗くする。画面の奥行きから、そこに何があるかを知る。空と、尾根の外は、昼のまま
uniform sampler2D depth_tex:hint_depth_texture,filter_nearest; uniform float wide=900.0; uniform float fade=1.0; uniform mat4 into; // into: 星の座標から、くぼ地の座標へ
void fragment(){
	float z=texture(depth_tex,SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v=INV_PROJECTION_MATRIX*vec4(vec3(SCREEN_UV,z)*2.0-1.0,1.0);
#else
	vec4 v=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,z,1.0);
#endif
	vec3 p=(into*(INV_VIEW_MATRIX*vec4(v.xyz/v.w,1.0))).xyz; float r=length(p.xz)/wide;
	ALBEDO=vec3(0.010,0.011,0.020); ALPHA=fade*0.58*smoothstep(1.0,0.30,r)*smoothstep(75.0,20.0,p.y);
}
