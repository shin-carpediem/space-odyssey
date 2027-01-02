shader_type spatial;
render_mode cull_back,skip_vertex_transform,shadows_disabled,specular_disabled;
#include "screen.gdshaderinc"
#include "haven.gdshaderinc"
// 当たった所からはじける岩のかけら (magic/volley.gd)。まとめて一回で描き、飛ぶ道は時計 age から出す
// 行列: x 列 = 飛びきる所まで、y 列 = 昇りきる高さ、z 列の長さ = 大きさ。INSTANCE_CUSTOM = (出る時刻, 種, 飛ぶ秒)
uniform vec3 col=vec3(0.05); uniform float age=0.0;
varying float seed;
void vertex(){
	vec4 c=INSTANCE_CUSTOM; float q=(age-c.x)/max(c.z,0.01), on=step(0.0,q)*smoothstep(1.0,0.8,q); seed=c.y; float a=seed*40.0+q*(4.0+9.0*seed), ca=cos(a), sa=sin(a), b=seed*77.0, cb=cos(b), sb=sin(b);
	mat3 m=mat3(vec3(cb,0.0,-sb),vec3(0.0,1.0,0.0),vec3(sb,0.0,cb))*mat3(vec3(1.0,0.0,0.0),vec3(0.0,ca,sa),vec3(0.0,-sa,ca));
	VERTEX=(VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz+MODEL_MATRIX[0].xyz*q+MODEL_MATRIX[1].xyz*4.0*q*(1.0-q)+m*(VERTEX*vec3(0.75+0.6*fract(seed*29.0),0.55+0.6*fract(seed*13.0),0.8+0.45*fract(seed*53.0)))*length(MODEL_MATRIX[2].xyz)*on,1.0)).xyz; NORMAL=normalize((VIEW_MATRIX*vec4(m*NORMAL,0.0)).xyz);
}
void fragment(){ if(sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard; ALBEDO=enc(col*(0.5+1.1*fract(seed*7.0))); ROUGHNESS=1.0; }
