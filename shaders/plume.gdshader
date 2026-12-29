shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled,shadows_disabled,skip_vertex_transform;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "swarm.gdshaderinc"
// 集まる塵の霞。かけらと同じ道すじで流れる、やわらかな煙
global uniform vec3 haze_col; uniform sampler2D depth_tex:hint_depth_texture,filter_nearest;
uniform vec3 dust; uniform vec3 light; varying float seed; varying float thick; varying float wide;
void vertex(){
	vec4 q=path(MODEL_MATRIX,INSTANCE_CUSTOM); vec3 at=(VIEW_MATRIX*vec4(q.xyz,1.0)).xyz; seed=INSTANCE_CUSTOM.y*50.0; thick=q.w*smoothstep(8.0,34.0,-at.z);
	wide=length(MODEL_MATRIX[2].xyz); VERTEX=at+vec3(VERTEX.xy*length(MODEL_MATRIX[2].xyz)*(0.4+0.6*q.w)*step(0.001,thick),0.0);
}
void fragment(){
	vec2 u=UV*2.0-1.0; float r=dot(u,u); if(r>1.0) discard;
	float n=vnoise(vec3(u*1.7+seed,game_time*0.18+seed)), f=vnoise(vec3(u*4.1-seed,game_time*0.3));
	float z=texture(depth_tex,SCREEN_UV).r, ndc=z;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc=z*2.0-1.0;
#endif
	vec4 b=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,ndc,1.0); float gap=z<=1e-7?1e6:VERTEX.z-b.z/b.w; // 物に触れる所は、線にならずやわらかく消える
	ALPHA=smoothstep(0.0,0.75,1.0-r-(1.0-n*0.65-f*0.35)*1.15+0.22)*0.8*thick*smoothstep(0.0,wide*0.3,gap);
	vec3 h=clamp(haze_col,vec3(0.0),vec3(1.0)); ALBEDO=enc(dust*(0.03+1.25*h)+light*(0.012+max(h.r,max(h.g,h.b))*(0.15+0.4*(1.0-r)))); // 昼は日を受けて明るく、夜は闇に沈む
}
