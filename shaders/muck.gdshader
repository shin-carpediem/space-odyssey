shader_type spatial;
render_mode cull_disabled;
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "screen.gdshaderinc"
#include "soil.gdshaderinc"
// 泥甲獣から飛ぶ泥の滴と、地面に残る泥の跡 (life/clods.gd の splat と smear)。一つずつ、いびつに
uniform float gloss=1.0; uniform float show=1.0; uniform bool flat_=false; // つや / 跡の現れ具合 0〜1 / 地面の跡か
varying vec3 m; varying vec3 rn; varying float low;
void vertex(){
	float id=fract(float(INSTANCE_ID)*0.379)*31.0; rn=NORMAL; low=VERTEX.y; VERTEX*=1.0+(flat_?1.1:0.8)*(vnoise(VERTEX*2.4+id)-0.5);
	if(flat_) VERTEX*=show; else VERTEX.xz+=vec2(sin(id*3.0+low*2.4),cos(id*5.0+low*2.0))*0.22*max(-low-0.2,0.0);
	m=VERTEX*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz))+id; }
void fragment(){
	vec3 n=normalize(NORMAL)*(FRONT_FACING?1.0:-1.0); float dist=length(VERTEX); float ro,h; vec4 g=earthen(m,normalize(rn));
	float wetness=gloss*(flat_?0.35*smoothstep(0.4,0.7,vnoise(m*0.7)):0.25+0.65*smoothstep(0.1,-0.6,low)); vec3 c=sludge(m,g,wetness,ro,h);
	if(flat_) c=mix(c,dec(soil.rgb)*(0.30+0.25*g.g),0.6); // 地面では薄く伸びて、下の土の色がまじる。黒い穴に見えないように
	ALBEDO=enc(c); ROUGHNESS=ro; METALLIC=0.0; SPECULAR=0.5; NORMAL=bump(n,VERTEX,h*smoothstep(110.0,15.0,dist)); }
