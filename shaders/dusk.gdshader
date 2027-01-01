shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,fog_disabled,cull_disabled,shadows_disabled;
// 光の矢を放っている間だけ、空と景色を少し暗く落とす (magic/volley.gd)
uniform float dark=0.0;
void vertex(){ POSITION=vec4(VERTEX.xy,1.0,1.0); } // いちばん手前の面。奥行きを見ない指定は、支度の写し (core/prewarm.gd) が足すものと重なるので書かない
void fragment(){ ALBEDO=vec3(0.0,0.004,0.016); ALPHA=dark; }
