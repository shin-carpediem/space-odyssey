shader_type spatial;
render_mode cull_disabled;
#include "noise.gdshaderinc"
#include "screen.gdshaderinc"
// 体に付いたもの: 苔、草の根、葦、つらら、砂岩の板、結晶、歯車など (life/bits.gd)。体と同じ骨で動く
// UV.x 垂れるものの、付け根から下がった長さ (TANGENT が、もとの垂れる向き) UV.y 付け根 0 〜 先 1 / 色 R 載っている泥の板の剝がれる順番 (板でなければ 0) G 板の上なら 1 B 一つずつの違い
uniform vec4 base:source_color; uniform vec4 tip:source_color; uniform float gloss=0.0; uniform float metal=0.0; uniform float glow=0.0; uniform float sway=0.0; uniform float shed=0.0;
global uniform float game_time;
varying float off; varying vec3 q;
void vertex(){
	q=VERTEX; off=COLOR.g>0.5?clamp((shed*1.25-COLOR.r)*4.0,0.0,1.0):0.0; // 泥の板が落ちれば、一緒に落ちる (mud.gdshader と同じ順番)
	VERTEX+=(vec3(0.0,-1.0,0.0)-TANGENT)*UV.x; // 体が傾いても、垂れるものは真下を向く
	VERTEX+=vec3(sin(game_time*1.3+COLOR.b*40.0),0.0,cos(game_time*1.1+COLOR.b*60.0))*sway*UV.y*UV.y; VERTEX.y=off>0.0?max(VERTEX.y-2.6*off*off,0.0):VERTEX.y;
}
void fragment(){
	if(off>0.97) discard;
	float s=vnoise(q*vec3(38.0,9.0,38.0)+COLOR.b*50.0); float d=fbm(q*7.0); vec3 c=mix(dec(base.rgb),dec(tip.rgb),smoothstep(0.1,0.9,UV.y+(d-0.5)*0.5))*(0.62+0.6*s)*(0.75+0.5*COLOR.b)*mix(0.55,1.0,smoothstep(0.0,0.25,UV.y));
	vec3 n=normalize(NORMAL)*(FRONT_FACING?1.0:-1.0); float rim=pow(1.0-abs(dot(n,VIEW)),2.0);
	ALBEDO=enc(c/(1.0+0.4*dot(c,c))); EMISSION=enc(dec(tip.rgb)*glow*(0.35+0.65*rim)*(0.8+0.2*sin(game_time*1.1+COLOR.b*30.0))); ROUGHNESS=mix(0.95,0.10,gloss); METALLIC=metal; SPECULAR=mix(0.2,0.7,gloss); NORMAL=n;
}
