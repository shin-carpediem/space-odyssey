shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled,shadows_disabled;
#include "noise.gdshaderinc"
#include "lumen.gdshaderinc"
// 闇の空 (内から見る球) と、黒い浅い水 (kind 1)。水は、映った街 (lumen.gdshader の mirror) の上に、薄い黒い膜として重なる
uniform vec3 town=vec3(0.0,0.0,-1.0); // 街の方角
varying vec3 w; varying flat vec3 eye; void vertex(){ w=(home*MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; eye=(home*vec4(CAMERA_POSITION_WORLD,1.0)).xyz; }
void fragment(){ vec3 v=normalize(w-eye); float y=max(v.y,0.0); vec3 to=normalize(heart-eye); float side=max(dot(normalize(v.xz+1e-5),normalize(to.xz+1e-5)),0.0);
	vec3 o=damp(v,1e4)*(0.35+0.65*side*side*side)*(0.75+0.5*vnoise(v*vec3(5.0,16.0,5.0)+TIME*0.02)); o+=(hash13(vec3(FRAGCOORD.xy,1.0))-0.5)/340.0; ALBEDO=lift(max(o,vec3(0.0))); } // 細かな粒で、なだらかな暗がりの段を消す
