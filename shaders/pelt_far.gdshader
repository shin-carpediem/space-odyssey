shader_type spatial;
render_mode cull_disabled;
// 遠くの動物。絵は使わず、点の色だけで描く
#include "pelt.gdshaderinc"
void vertex(){ gloss=0.0; leafy=0.0; way=(MODELVIEW_MATRIX*vec4(TANGENT,0.0)).xyz; }
void fragment(){ vec3 c=tame(dec(COLOR.rgb)); float fr=pow(1.0-max(dot(NORMAL,VIEW),0.0),3.0); ALBEDO=enc(mix(c,c*1.3+0.01,fr*0.5)); ROUGHNESS=0.9; SPECULAR=0.2; }
