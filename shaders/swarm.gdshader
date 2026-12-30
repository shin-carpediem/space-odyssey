shader_type spatial;
render_mode cull_disabled,shadows_disabled,skip_vertex_transform;
#include "screen.gdshaderinc"
#include "swarm.gdshaderinc"
// 集まるかけら。石の粉の色で、ところどころガラスのようにきらめく
uniform vec3 dust; uniform vec3 light; varying float glint; varying float tone;
void vertex(){
	vec4 q=path(MODEL_MATRIX,INSTANCE_CUSTOM); float s=INSTANCE_CUSTOM.y; float a=game_time*(0.6+s*1.8)+s*80.0; vec3 v=VERTEX*max(length(MODEL_MATRIX[2].xyz),distance(q.xyz,CAMERA_POSITION_WORLD)*0.0045)*q.w*smoothstep(1.5,9.0,distance(q.xyz,CAMERA_POSITION_WORLD)); /* 遠くても粒として見え、目の前では画面をふさがない大きさに */ vec3 n=NORMAL;
	mat2 r=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a))); v.xy=r*v.xy; n.xy=r*n.xy; v.yz=r*v.yz; n.yz=r*n.yz;
	VERTEX=(VIEW_MATRIX*vec4(q.xyz+v,1.0)).xyz; NORMAL=normalize(mat3(VIEW_MATRIX)*n); glint=INSTANCE_CUSTOM.z; tone=0.6+0.8*fract(s*57.0);
}
void fragment(){
	vec3 n=FRONT_FACING?NORMAL:-NORMAL; float k=pow(max(dot(n,VIEW),0.0),24.0);
	ALBEDO=enc(dust*tone); ROUGHNESS=0.9; EMISSION=enc(light*(glint*2.2+k*(0.35+glint*2.2)));
}
