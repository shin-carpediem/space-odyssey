shader_type spatial;
render_mode cull_disabled;
// 遠くの動物。小さな絵一枚と、房や羽 (点の色の A=1) は点の色で描く
#include "pelt.gdshaderinc"
void vertex(){ gloss=0.0; leafy=COLOR.a; way=(MODELVIEW_MATRIX*vec4(TANGENT,0.0)).xyz; }
void fragment(){ vec3 c=tame(dec(mix(texture(pelt,UV).rgb,COLOR.rgb,COLOR.a))); float fr=pow(1.0-max(dot(NORMAL,VIEW),0.0),3.0); dye=c; ALBEDO=enc(mix(c,c*1.3+0.01,fr*0.5)); ROUGHNESS=0.9; SPECULAR=0.2; }
