shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled,shadows_disabled,blend_mix,depth_draw_never;
#define SHADE
#include "noise.gdshaderinc"
#include "works.gdshaderinc"
#include "sheet.gdshaderinc"
// 折り板が床に落とす、やわらかい影。形を真下へつぶし、高い所ほど薄い
void fragment(){ float high=q.y+20.0; ALBEDO=vec3(0.02,0.012,0.006); ALPHA=0.42*smoothstep(7.0,0.0,high)*smoothstep(0.0,0.35,min(min(s.x+size.x*0.5,size.x*0.5-s.x),min(s.y,size.y-s.y))+0.1); }
