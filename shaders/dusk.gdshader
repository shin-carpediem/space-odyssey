shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,depth_test_disabled,fog_disabled,cull_disabled,shadows_disabled;
// 光の矢を放っている間だけ、空と景色を少し暗く落とす (magic/volley.gd)
uniform float dark=0.0;
void vertex(){ POSITION=vec4(VERTEX.xy,0.5,1.0); }
void fragment(){ ALBEDO=vec3(0.0,0.004,0.016); ALPHA=dark; }
