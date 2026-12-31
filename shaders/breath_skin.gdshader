shader_type canvas_item;
render_mode unshaded,blend_disabled;
#include "noise.gdshaderinc"
#include "breath.gdshaderinc"
// 岩肌の模様を、一度だけ絵にする [継ぎ目までの隔たり (1 m まで), 板の番号, 割れ目の開く所, 岩の粗い模様]
uniform vec4 mid;
void fragment(){ vec2 q=mid.xy+(UV-0.5)*SHEET, s=plate(q); vec3 p=vec3(q,mid.z)*2.4; COLOR=vec4(min(s.x,1.0),s.y,vnoise(vec3(q*0.55,3.0)),0.5*vnoise(p)+0.25*vnoise(p*2.03+17.1)+0.234); }
