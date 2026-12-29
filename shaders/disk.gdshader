shader_type spatial;
render_mode unshaded,cull_disabled,blend_add,depth_draw_never,fog_disabled;
#include "haven.gdshaderinc"
#include "screen.gdshaderinc"
global uniform float game_time;
#include "noise.gdshaderinc"
uniform float fade=1.0;
varying vec3 p;
void vertex(){ p=VERTEX; }
void fragment(){
	if(sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard; // 守りの円の中には描かない
	float r=length(p.xz)*2.0; float an=atan(p.z,p.x);
	float sp=an+3.0/(r+0.1)-game_time*0.25/(r+0.2);
	float n=fbm(vec3(cos(sp)*3.0,sin(sp)*3.0,r*14.0));
	float a=smoothstep(0.2,0.26,r)*pow(max(1.0-r,0.0),1.3);
	ALBEDO=mix(vec3(1.0,0.35,0.08),vec3(1.0,0.9,0.75),smoothstep(0.6,0.2,r))*a*pow(n,1.6)*14.0*(1.0+0.6*sin(an));
	ALBEDO=enc_add(ALBEDO*fade);
}
