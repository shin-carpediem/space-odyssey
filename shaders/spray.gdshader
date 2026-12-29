shader_type spatial;
render_mode cull_disabled,depth_draw_never,skip_vertex_transform;
#include "screen.gdshaderinc"
// 滝の足もとの水煙。こちらを向く板 (UV2 が中心からのずれ) に、立ちのぼって薄れる霧を描く。物に触れる所と、目の前ではやわらかく消える
global uniform float game_time; uniform sampler2D depth_tex:hint_depth_texture,filter_nearest;
uniform sampler2D tex:repeat_enable,filter_linear_mipmap; varying float id; varying float full; // 板ごとの模様のずれ / 濃さ
void vertex(){
	id=COLOR.r*37.0; full=COLOR.g; vec3 v=(MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz; vec3 up=normalize((MODELVIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz); vec3 side=normalize(cross(up,-v));
	v+=side*UV2.x+up*UV2.y; POSITION=PROJECTION_MATRIX*vec4(v,1.0); VERTEX=v; NORMAL=up;
}
void fragment(){
	float r=length(UV); if(r>1.0) discard;
	float z=texture(depth_tex,SCREEN_UV).r; float ndc=z;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc=z*2.0-1.0;
#endif
	vec4 b=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,ndc,1.0); float gap=VERTEX.z-b.z/b.w;
	float t=game_time; float puff=texture(tex,UV*0.16+vec2(id,-t*0.05)).r*0.6+texture(tex,UV*0.4+vec2(id+t*0.01,-t*0.09)).r*0.4;
	float a=smoothstep(1.0,0.15,r)*smoothstep(0.28,0.8,puff+0.18*(1.0-r));
	ALBEDO=enc(vec3(0.72,0.77,0.8)); ROUGHNESS=1.0; SPECULAR=0.0; BACKLIGHT=vec3(0.4);
	ALPHA=a*0.55*full*smoothstep(0.0,5.0,gap)*smoothstep(3.0,14.0,-VERTEX.z);
}
