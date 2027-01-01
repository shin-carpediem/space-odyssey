shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled,shadows_disabled,blend_mix,depth_draw_never;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
// 折り板が倒れ込む所 (life/sheet.gd)。落ちてくる板の影が濃く、輪郭も固くなっていき、そのふちで、床が焼けて光る。面は板より EDGE だけ広く、光が外へにじむ
uniform float ready=0.0; uniform vec2 size=vec2(4.0,9.0); const float EDGE=0.8;
void fragment(){ vec2 p=(abs(UV-0.5))*(size+2.0*EDGE), b=p-size*0.5; float d=length(max(b,0.0))+min(max(b.x,b.y),0.0), g=vnoise(vec3((UV-0.5)*size*3.0,1.0)); // d: 倒れる所のふちまで。中が負
	float on=smoothstep(0.0,0.10,ready), dark=smoothstep(0.0,-mix(1.5,0.12,ready),d)*mix(0.30,0.86,ready*ready), core=smoothstep(0.075,0.03,abs(d+0.05)), glow=exp(-abs(d+0.05)*mix(9.0,4.5,ready))*(0.55+0.45*g)*smoothstep(EDGE,EDGE*0.6,d);
	float hot=mix(0.55,1.0,ready)*(0.92+0.08*sin(ready*ready*60.0)); vec3 c=mix(vec3(1.0,0.26,0.04),vec3(1.0,0.80,0.46),core*(0.35+0.65*ready)); float a=max(core,glow*0.75)*hot; ALBEDO=enc(mix(vec3(0.012,0.007,0.004),c,a/max(a+dark*(1.0-a),1e-4))); ALPHA=on*(a+dark*(1.0-a)); }
