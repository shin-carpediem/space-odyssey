shader_type spatial;
#include "noise.gdshaderinc"
#include "screen.gdshaderinc"
// 透けるガラスの丸屋根や器の、戻る途中の姿。ふだんは Themes.glass の材質が描く
#include "rebirth.gdshaderinc"
uniform vec4 col:source_color;
void vertex(){ re_c=INSTANCE_CUSTOM; re_p=VERTEX; }
void fragment(){
	vec3 re=re_stage(re_c,re_p,length(VERTEX)); if(re.x<0.0) discard;
	ALBEDO=mix(col.rgb,re_dust,re.x); METALLIC=0.3; ROUGHNESS=mix(0.08,0.8,re.x); EMISSION=col.rgb*0.15*(1.0-re.x)+re_light*re.y; ALPHA=max(col.a,max(re.x*0.8,re.z));
}
