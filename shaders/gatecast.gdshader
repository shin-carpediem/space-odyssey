shader_type spatial;
render_mode unshaded,blend_premul_alpha,depth_draw_never,depth_test_disabled,cull_front,fog_disabled,shadows_disabled;
#include "noise.gdshaderinc"
#include "screen.gdshaderinc"
#include "haven.gdshaderinc"
#include "crag.gdshaderinc"
// 空中の陣が、真下の地面や木や建物へ落とす光と影。奥行きを読んで映すので、起伏があっても浮かない
uniform sampler2D depth_tex:hint_depth_texture,filter_nearest;
uniform vec3 col; uniform float open=0.0; uniform float gone=0.0; uniform float hot=0.0; uniform float close=0.0; // close: 落ちてくる物が地面に迫るほど、その影が濃い
varying mat4 back;
void vertex(){ back=inverse(MODELVIEW_MATRIX); }
void fragment(){
	float z=texture(depth_tex,SCREEN_UV).r; if(z<=1e-7) discard; float ndc=z;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc=z*2.0-1.0;
#endif
	vec4 q=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,ndc,1.0); vec3 p=(back*vec4(q.xyz/q.w,1.0)).xyz; if(abs(p.y)>1.0) discard; if(sheltered((INV_VIEW_MATRIX*vec4(q.xyz/q.w,1.0)).xyz)) discard; // 守りの円の中には映さない
	float r=length(p.xz); if(r>1.0) discard;
	vec4 s=crag(p.xz,open,gone,hot,TIME);
	float shade=max(smoothstep(1.0,0.75,r)*0.34*open*(1.0-gone),smoothstep(CORE*1.15,CORE*0.55,r)*close*0.72);
	vec3 c=(col*(s.x*0.42+s.y*0.35)+vec3(1.0,0.2,0.04)*s.z*0.14)*(1.0-close);
	ALBEDO=enc(c)*0.8; ALPHA=max(shade,veil(c)*0.6);
}
